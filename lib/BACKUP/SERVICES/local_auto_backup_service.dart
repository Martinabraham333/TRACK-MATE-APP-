import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';
import 'package:track_mate/BACKUP/SERVICES/google_drive_backup_service.dart';

class LocalAutoBackupService {
  LocalAutoBackupService._();
  static final LocalAutoBackupService instance = LocalAutoBackupService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.track_mate/local_backup');
  static const String latestBackupFileName = 'track_mate_latest.tmbk';
  static const Duration _debounceDuration = Duration(milliseconds: 1500);

  Timer? _debounceTimer;
  bool _isRunning = false;
  bool _pendingRerun = false;
  int _pauseDepth = 0;

  final ValueNotifier<String?> lastErrorNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<bool> isSyncingNotifier = ValueNotifier<bool>(false);

  Future<T> pauseDuring<T>(Future<T> Function() action) async {
    _pauseDepth++;
    try {
      return await action();
    } finally {
      _pauseDepth = (_pauseDepth - 1).clamp(0, 1000);
    }
  }

  /// Schedules a debounced automatic local backup after a database mutation.
  /// Rapid consecutive writes are coalesced into a single safe backup update.
  void notifyDatabaseChanged() {
    if (_pauseDepth > 0 || Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      unawaited(runBackupIfNeeded());
      unawaited(GoogleDriveBackupService.instance.runAutoBackupIfNeeded());
    });
  }

  Future<bool> pickBackupFolder() async {
    if (Platform.isAndroid) {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('pickBackupFolder');
      if (result == null) return false;
      final uri = result['uri']?.toString();
      final label = result['label']?.toString();
      if (uri == null || uri.isEmpty) return false;

      final prefs = await BackupPreferencesService.instance.load();
      await BackupPreferencesService.instance.save(
        prefs.copyWith(
          localBackupFolderUri: uri,
          localBackupFolderLabel: label ?? 'Selected Folder',
          autoLocalBackupEnabled: true,
        ),
      );
      await runBackupIfNeeded(force: true);
      return true;
    }

    final dirPath = await FilePicker.getDirectoryPath(
      dialogTitle: 'Select Automatic Backup Folder',
    );
    if (dirPath == null || dirPath.trim().isEmpty) return false;

    final prefs = await BackupPreferencesService.instance.load();
    await BackupPreferencesService.instance.save(
      prefs.copyWith(
        localBackupFolderUri: dirPath,
        localBackupFolderLabel: dirPath,
        autoLocalBackupEnabled: true,
      ),
    );
    await runBackupIfNeeded(force: true);
    return true;
  }

  Future<void> clearCustomFolder() async {
    final prefs = await BackupPreferencesService.instance.load();
    await BackupPreferencesService.instance.save(
      prefs.copyWith(clearLocalBackupFolder: true),
    );
    if (prefs.autoLocalBackupEnabled) {
      await runBackupIfNeeded(force: true);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await BackupPreferencesService.instance.load();
    await BackupPreferencesService.instance.save(
      prefs.copyWith(autoLocalBackupEnabled: enabled),
    );
    if (enabled) {
      await runBackupIfNeeded(force: true);
    } else {
      _debounceTimer?.cancel();
      lastErrorNotifier.value = null;
    }
  }

  /// Flushes any pending debounced backup immediately (e.g. when app goes to background).
  Future<void> flushPendingBackup() async {
    if (_debounceTimer?.isActive ?? false) {
      _debounceTimer?.cancel();
      await runBackupIfNeeded();
      await GoogleDriveBackupService.instance.runAutoBackupIfNeeded();
    }
  }

  /// Creates/updates the latest `.tmbk` backup outside app private storage.
  /// Validates the complete backup before replacing the previous one, and skips
  /// copying if the database + settings checksum has not changed.
  Future<bool> runBackupIfNeeded({bool force = false}) async {
    if (_pauseDepth > 0) return false;
    if (_isRunning) {
      _pendingRerun = true;
      return false;
    }

    _isRunning = true;
    isSyncingNotifier.value = true;
    try {
      final prefs = await BackupPreferencesService.instance.load();
      if (!prefs.autoLocalBackupEnabled) {
        return false;
      }

      final bundle =
          await DatabaseBackupManager.instance.createPortableBackupBundle();
      if (!force &&
          prefs.lastLocalBackupChecksum != null &&
          prefs.lastLocalBackupChecksum == bundle.dbSha256) {
        return false;
      }

      final validation =
          await DatabaseBackupManager.instance.validateBackupBytes(bundle.bytes);
      if (!validation.isValid) {
        lastErrorNotifier.value = validation.errorMessage ??
            'New backup validation failed; previous backup preserved.';
        return false;
      }

      String? locationLabel;
      if (Platform.isAndroid) {
        final res = await _channel.invokeMapMethod<String, dynamic>(
          'writeBackup',
          <String, dynamic>{
            'treeUri': prefs.localBackupFolderUri,
            'fileName': latestBackupFileName,
            'bytes': bundle.bytes,
          },
        );
        if (res == null || res['success'] != true) {
          final msg = res?['error']?.toString() ??
              'Could not update automatic local backup.';
          lastErrorNotifier.value = msg;
          return false;
        }
        locationLabel = res['location']?.toString();
      } else {
        final folder = prefs.localBackupFolderUri;
        if (folder == null || folder.isEmpty) {
          lastErrorNotifier.value =
              'Select a backup folder to enable automatic local backups.';
          return false;
        }
        locationLabel = await _writeAtomicallyToDirectory(
          folder,
          latestBackupFileName,
          bundle.bytes,
        );
      }

      lastErrorNotifier.value = null;
      final refreshed = await BackupPreferencesService.instance.load();
      await BackupPreferencesService.instance.save(
        refreshed.copyWith(
          lastLocalBackupChecksum: bundle.dbSha256,
          lastBackupAt: DateTime.now().toIso8601String(),
          lastBackupSource: locationLabel != null
              ? 'Auto ($locationLabel)'
              : 'Auto Local Backup',
        ),
      );
      return true;
    } on BackupException catch (e) {
      lastErrorNotifier.value = e.message;
      return false;
    } catch (e) {
      lastErrorNotifier.value = 'Auto-backup paused: $e';
      return false;
    } finally {
      _isRunning = false;
      isSyncingNotifier.value = false;
      if (_pendingRerun) {
        _pendingRerun = false;
        unawaited(runBackupIfNeeded());
      }
    }
  }

  Future<String> _writeAtomicallyToDirectory(
    String dirPath,
    String fileName,
    Uint8List bytes,
  ) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final target = File(p.join(dir.path, fileName));
    final temp = File(p.join(dir.path, '$fileName.tmp'));
    final prev = File(p.join(dir.path, '$fileName.prev'));

    await temp.writeAsBytes(bytes, flush: true);
    if (await temp.length() != bytes.length) {
      await temp.delete();
      throw const BackupException('Incomplete backup write.');
    }

    if (await target.exists()) {
      if (await prev.exists()) await prev.delete();
      await target.rename(prev.path);
      try {
        await temp.rename(target.path);
        if (await prev.exists()) await prev.delete();
      } catch (e) {
        if (await prev.exists() && !await target.exists()) {
          await prev.rename(target.path);
        }
        rethrow;
      }
    } else {
      await temp.rename(target.path);
    }
    return target.path;
  }
}
