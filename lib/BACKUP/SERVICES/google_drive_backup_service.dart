import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';

class GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}

class GoogleDriveBackupFile {
  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int sizeBytes;

  const GoogleDriveBackupFile({
    required this.id,
    required this.name,
    this.modifiedTime,
    this.sizeBytes = 0,
  });
}

class GoogleDriveBackupService {
  GoogleDriveBackupService._();
  static final GoogleDriveBackupService instance =
      GoogleDriveBackupService._();

  static const String _backupFolderName = 'Thaalam Life Tracker Backups';
  static const String latestDriveBackupFileName = 'track_mate_latest.tmbk';

  final ValueNotifier<String?> lastErrorNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<bool> isSyncingNotifier = ValueNotifier<bool>(false);
  bool _autoRunning = false;
  bool _autoPending = false;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[drive.DriveApi.driveFileScope],
  );

  GoogleSignInAccount? get currentUser => _googleSignIn.currentUser;
  String? get currentUserEmail => _googleSignIn.currentUser?.email;

  Future<GoogleSignInAccount?> restorePreviousSignIn() async {
    try {
      return await _googleSignIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount> signIn() async {
    try {
      final existing =
          _googleSignIn.currentUser ?? await _googleSignIn.signIn();
      if (existing == null) {
        throw const BackupException('Google Sign-In was cancelled.');
      }
      return existing;
    } on PlatformException catch (e, st) {
      debugPrint('GoogleDriveBackupService.signIn error: $e\n$st');
      if (e.code == 'channel-error') {
        throw const BackupException(
          'Google Sign-In plugin is not linked in this build. Please stop the app, run "flutter clean && flutter pub get", and rebuild.',
        );
      }
      rethrow;
    } catch (e, st) {
      debugPrint('GoogleDriveBackupService.signIn error: $e\n$st');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      await _googleSignIn.signOut();
    }
  }

  Future<drive.DriveApi> _getDriveApi() async {
    final account = await signIn();
    final headers = await account.authHeaders;
    return drive.DriveApi(GoogleAuthClient(headers));
  }

  Future<String> _getOrCreateBackupFolderId(drive.DriveApi api) async {
    final found = await api.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$_backupFolderName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
      pageSize: 1,
    );
    final existing = found.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      return existing.first.id!;
    }

    final folder = drive.File()
      ..name = _backupFolderName
      ..mimeType = 'application/vnd.google-apps.folder';
    final created = await api.files.create(folder, $fields: 'id');
    if (created.id == null) {
      throw const BackupException('Unable to create Thaalam Life Tracker folder on Google Drive.');
    }
    return created.id!;
  }

  Future<GoogleDriveBackupFile> uploadBackupToDrive({
    String? customFileName,
  }) async {
    try {
      final api = await _getDriveApi();
      final folderId = await _getOrCreateBackupFolderId(api);
      final bundle =
          await DatabaseBackupManager.instance.createPortableBackupBundle();

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName =
          (customFileName != null && customFileName.trim().isNotEmpty)
              ? customFileName.trim()
              : 'track_mate_backup_$timestamp.${DatabaseBackupManager.backupFileExtension}';

      final driveFile = drive.File()
        ..name = fileName
        ..parents = <String>[folderId];

      final media = drive.Media(
        Stream<List<int>>.value(bundle.bytes),
        bundle.bytes.length,
      );

      final uploaded = await api.files.create(
        driveFile,
        uploadMedia: media,
        $fields: 'id, name, modifiedTime, size',
      );

      await BackupPreferencesService.instance.markLastBackup('Google Drive');

      return GoogleDriveBackupFile(
        id: uploaded.id ?? '',
        name: uploaded.name ?? fileName,
        modifiedTime: uploaded.modifiedTime,
        sizeBytes: int.tryParse(uploaded.size ?? '') ?? bundle.bytes.length,
      );
    } catch (e, st) {
      debugPrint('GoogleDriveBackupService.uploadBackupToDrive error: $e\n$st');
      rethrow;
    }
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    if (enabled) {
      await signIn();
    }
    final prefs = await BackupPreferencesService.instance.load();
    await BackupPreferencesService.instance.save(
      prefs.copyWith(autoDriveBackupEnabled: enabled),
    );
    if (enabled) {
      await runAutoBackupIfNeeded(force: true);
    } else {
      lastErrorNotifier.value = null;
    }
  }

  Future<String?> _findLatestAutoFileId(
    drive.DriveApi api,
    String folderId,
  ) async {
    final found = await api.files.list(
      q: "name = '$latestDriveBackupFileName' and '$folderId' in parents and trashed = false",
      spaces: 'drive',
      $fields: 'files(id)',
      pageSize: 1,
    );
    final files = found.files;
    if (files != null && files.isNotEmpty) {
      return files.first.id;
    }
    return null;
  }

  /// Automatically uploads/updates `track_mate_latest.tmbk` on Google Drive
  /// when Auto-Backup to Google Drive is enabled and the user is signed in.
  Future<bool> runAutoBackupIfNeeded({bool force = false}) async {
    if (_autoRunning) {
      _autoPending = true;
      return false;
    }

    _autoRunning = true;
    isSyncingNotifier.value = true;
    try {
      final prefs = await BackupPreferencesService.instance.load();
      if (!prefs.autoDriveBackupEnabled) {
        return false;
      }

      final account = _googleSignIn.currentUser ?? await restorePreviousSignIn();
      if (account == null) {
        return false;
      }

      final bundle =
          await DatabaseBackupManager.instance.createPortableBackupBundle();
      if (!force &&
          prefs.lastDriveBackupChecksum != null &&
          prefs.lastDriveBackupChecksum == bundle.dbSha256) {
        return true;
      }

      final headers = await account.authHeaders;
      final api = drive.DriveApi(GoogleAuthClient(headers));
      final folderId = await _getOrCreateBackupFolderId(api);

      String? existingId = prefs.driveLatestFileId;
      existingId ??= await _findLatestAutoFileId(api, folderId);

      final media = drive.Media(
        Stream<List<int>>.value(bundle.bytes),
        bundle.bytes.length,
      );

      drive.File savedFile;
      if (existingId != null && existingId.isNotEmpty) {
        try {
          savedFile = await api.files.update(
            drive.File()..name = latestDriveBackupFileName,
            existingId,
            uploadMedia: media,
            $fields: 'id, name',
          );
        } catch (_) {
          // If the old file was deleted from Drive, create a fresh one.
          final freshMedia = drive.Media(
            Stream<List<int>>.value(bundle.bytes),
            bundle.bytes.length,
          );
          savedFile = await api.files.create(
            drive.File()
              ..name = latestDriveBackupFileName
              ..parents = <String>[folderId],
            uploadMedia: freshMedia,
            $fields: 'id, name',
          );
        }
      } else {
        savedFile = await api.files.create(
          drive.File()
            ..name = latestDriveBackupFileName
            ..parents = <String>[folderId],
          uploadMedia: media,
          $fields: 'id, name',
        );
      }

      final refreshedPrefs = await BackupPreferencesService.instance.load();
      await BackupPreferencesService.instance.save(
        refreshedPrefs.copyWith(
          lastDriveBackupChecksum: bundle.dbSha256,
          driveLatestFileId: savedFile.id ?? existingId,
          lastBackupAt: DateTime.now().toIso8601String(),
          lastBackupSource: 'Google Drive (Auto)',
        ),
      );
      lastErrorNotifier.value = null;
      return true;
    } catch (e, st) {
      debugPrint('GoogleDriveBackupService.runAutoBackupIfNeeded error: $e\n$st');
      lastErrorNotifier.value = e.toString();
      return false;
    } finally {
      _autoRunning = false;
      isSyncingNotifier.value = false;
      if (_autoPending) {
        _autoPending = false;
        unawaited(runAutoBackupIfNeeded());
      }
    }
  }

  Future<List<GoogleDriveBackupFile>> listBackupFiles() async {
    final api = await _getDriveApi();
    final res = await api.files.list(
      q: "trashed = false and (name contains '.tmbk' or name contains '.db')",
      orderBy: 'modifiedTime desc',
      spaces: 'drive',
      $fields: 'files(id, name, modifiedTime, size)',
      pageSize: 50,
    );

    final files = res.files ?? const <drive.File>[];
    return files
        .where((f) => f.id != null && f.name != null)
        .map(
          (f) => GoogleDriveBackupFile(
            id: f.id!,
            name: f.name!,
            modifiedTime: f.modifiedTime,
            sizeBytes: int.tryParse(f.size ?? '') ?? 0,
          ),
        )
        .toList();
  }

  Future<Uint8List> downloadBackupBytes(String fileId) async {
    final api = await _getDriveApi();
    final response = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (response is! drive.Media) {
      throw const BackupException('Unable to download selected Google Drive file.');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
