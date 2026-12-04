import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';

class PortableBackupBundle {
  final Uint8List bytes;
  final String dbSha256;

  const PortableBackupBundle({
    required this.bytes,
    required this.dbSha256,
  });
}

class DatabaseBackupManager {
  DatabaseBackupManager._();
  static final DatabaseBackupManager instance = DatabaseBackupManager._();

  static const String backupFileExtension = 'tmbk';
  static const String _dbFileName = 'trackmate.db';
  static const String _metadataFileName = 'metadata.json';
  static const String _preferencesFileName = 'preferences.json';
  static const String _diaryRecoveryFileName = 'diary_recovery.json';
  static const String _filesPrefix = 'files/';

  static const List<String> _restorablePrefKeys = [
    'app_theme_mode',
    'profile_nickname',
    'profile_full_name',
    'profile_bio',
    'profile_image_path',
    'profile_avatar_preset',
    'profile_setup_completed',
    'notif_master_enabled',
    'notif_expense_enabled',
    'notif_workout_enabled',
    'notif_diary_enabled',
    'notif_notes_enabled',
    'notif_sound_enabled',
    'notif_vibration_enabled',
    'notif_personal_reminder_sound',
  ];

  static const List<String> _allTables = [
    'CATEGORY',
    'EXPENSE',
    'INCOME',
    'BUDGET',
    'WORKOUT',
    'WORKOUT_LOG',
    'exercises',
    'workouts',
    'workout_details',
    'DIARY_ENTRY',
    'QUICK_NOTE',
    'REMINDER',
  ];

  Future<String> getDatabaseFilePath() async {
    final dbDir = await getDatabasesPath();
    return p.join(dbDir, _dbFileName);
  }

  /// Flushes SQLite WAL pages safely and reads the complete database file
  /// plus table metadata into a portable `.tmbk` ZIP archive.
  Future<Uint8List> createPortableBackupBytes() async {
    final bundle = await createPortableBackupBundle();
    return bundle.bytes;
  }

  /// Creates the portable `.tmbk` archive (SQLite database + app preferences +
  /// profile image + encrypted diary recovery bundle) along with a combined
  /// SHA-256 checksum so automatic backups skip redundant writes when unchanged.
  Future<PortableBackupBundle> createPortableBackupBundle() async {
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {}

    final dbPath = await getDatabaseFilePath();
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      throw const BackupException('Local database file not found.');
    }

    final dbBytes = await dbFile.readAsBytes();
    final counts = await _collectTableCounts(db);
    final dbChecksum = sha256.convert(dbBytes).toString();
    final bundleHashes = <String, String>{};

    final archive = Archive()
      ..addFile(ArchiveFile(_dbFileName, dbBytes.length, dbBytes));

    // 1. Collect preferences (theme, profile, notifications) & avatar file
    final prefs = await SharedPreferences.getInstance();
    final prefsPayload = <String, dynamic>{};
    for (final key in _restorablePrefKeys) {
      if (key == 'profile_image_path') continue;
      if (prefs.containsKey(key)) {
        prefsPayload[key] = prefs.get(key);
      }
    }

    final rawAvatarPath = prefs.getString('profile_image_path');
    if (rawAvatarPath != null && rawAvatarPath.isNotEmpty) {
      final avatarFile = File(rawAvatarPath);
      if (await avatarFile.exists()) {
        final avatarBytes = await avatarFile.readAsBytes();
        final ext = p.extension(rawAvatarPath).isNotEmpty
            ? p.extension(rawAvatarPath)
            : '.jpg';
        final avatarArchivePath = '${_filesPrefix}profile_avatar$ext';
        prefsPayload['avatarArchivePath'] = avatarArchivePath;
        bundleHashes[avatarArchivePath] =
            sha256.convert(avatarBytes).toString();
        archive.addFile(
          ArchiveFile(avatarArchivePath, avatarBytes.length, avatarBytes),
        );
      }
    }

    final prefsBytes = Uint8List.fromList(utf8.encode(jsonEncode(prefsPayload)));
    bundleHashes[_preferencesFileName] = sha256.convert(prefsBytes).toString();
    archive.addFile(
      ArchiveFile(_preferencesFileName, prefsBytes.length, prefsBytes),
    );

    // 2. Collect encrypted diary recovery bundle (never raw keys or passcodes)
    final diaryRecovery = await DiaryCryptoService().exportRecoveryBundle();
    if (diaryRecovery != null) {
      final recoveryBytes =
          Uint8List.fromList(utf8.encode(jsonEncode(diaryRecovery)));
      bundleHashes[_diaryRecoveryFileName] =
          sha256.convert(recoveryBytes).toString();
      archive.addFile(
        ArchiveFile(
          _diaryRecoveryFileName,
          recoveryBytes.length,
          recoveryBytes,
        ),
      );
    }

    final metadata = BackupMetadata(
      appName: 'Track Mate',
      backupFormatVersion: 2,
      schemaVersion: 8,
      createdAt: DateTime.now().toIso8601String(),
      tableCounts: counts,
      checksumSha256: dbChecksum,
      bundleFilesSha256: bundleHashes,
    );

    final metaBytes = utf8.encode(jsonEncode(metadata.toJson()));
    archive.addFile(ArchiveFile(_metadataFileName, metaBytes.length, metaBytes));

    final combinedSignature = sha256
        .convert(utf8.encode('$dbChecksum|${jsonEncode(bundleHashes)}'))
        .toString();

    final encoded = ZipEncoder().encode(archive) ?? const <int>[];
    return PortableBackupBundle(
      bytes: Uint8List.fromList(encoded),
      dbSha256: combinedSignature,
    );
  }

  Future<Map<String, int>> _collectTableCounts(Database database) async {
    final counts = <String, int>{};
    for (final table in _allTables) {
      try {
        final res = await database.rawQuery('SELECT COUNT(*) AS C FROM $table');
        counts[table] = (res.first['C'] as num?)?.toInt() ?? 0;
      } catch (_) {
        counts[table] = 0;
      }
    }
    return counts;
  }

  /// Validates a `.tmbk` bundle (or raw `.db` SQLite file) for structure,
  /// checksum, SQLite magic header, integrity check, and required tables.
  Future<BackupValidationResult> validateBackupBytes(Uint8List rawBytes) async {
    if (rawBytes.isEmpty) {
      return const BackupValidationResult(
        isValid: false,
        errorMessage: 'Selected backup file is empty.',
      );
    }

    Uint8List? extractedDb;
    BackupMetadata? metadata;
    Map<String, dynamic>? preferencesJson;
    Map<String, dynamic>? diaryRecoveryJson;
    String? avatarFileName;
    Uint8List? avatarBytes;
    final archivedHashes = <String, String>{};

    // 1. Check if raw SQLite file directly
    if (_hasSqliteHeader(rawBytes)) {
      extractedDb = rawBytes;
    } else {
      // 2. Decode portable `.tmbk` ZIP archive
      try {
        final archive = ZipDecoder().decodeBytes(rawBytes);
        for (final file in archive) {
          if (!file.isFile) continue;
          final fileBytes = Uint8List.fromList(file.content as List<int>);
          if (file.name == _dbFileName) {
            extractedDb = fileBytes;
          } else if (file.name == _metadataFileName) {
            final jsonMap = jsonDecode(utf8.decode(fileBytes))
                as Map<String, dynamic>;
            metadata = BackupMetadata.fromJson(jsonMap);
          } else if (file.name == _preferencesFileName) {
            archivedHashes[file.name] = sha256.convert(fileBytes).toString();
            preferencesJson =
                jsonDecode(utf8.decode(fileBytes)) as Map<String, dynamic>;
          } else if (file.name == _diaryRecoveryFileName) {
            archivedHashes[file.name] = sha256.convert(fileBytes).toString();
            diaryRecoveryJson =
                jsonDecode(utf8.decode(fileBytes)) as Map<String, dynamic>;
          } else if (file.name.startsWith(_filesPrefix)) {
            archivedHashes[file.name] = sha256.convert(fileBytes).toString();
            avatarFileName = file.name;
            avatarBytes = fileBytes;
          }
        }
      } catch (_) {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'Invalid or corrupted backup archive.',
        );
      }
    }

    if (extractedDb == null || !_hasSqliteHeader(extractedDb)) {
      return const BackupValidationResult(
        isValid: false,
        errorMessage: 'Backup does not contain a valid Track Mate database.',
      );
    }

    if (metadata != null && metadata.checksumSha256.isNotEmpty) {
      final actualChecksum = sha256.convert(extractedDb).toString();
      if (actualChecksum != metadata.checksumSha256) {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'Backup checksum mismatch. File may be corrupted.',
        );
      }
      for (final entry in metadata.bundleFilesSha256.entries) {
        final actual = archivedHashes[entry.key];
        if (actual == null || actual != entry.value) {
          return BackupValidationResult(
            isValid: false,
            errorMessage:
                'Backup integrity check failed for ${entry.key}. File may be corrupted.',
          );
        }
      }
    }

    // 3. Open in a temporary database to verify SQLite integrity & tables
    final dbDir = await getDatabasesPath();
    final tempPath = p.join(
      dbDir,
      'validate_${DateTime.now().millisecondsSinceEpoch}.db',
    );
    Database? tempDb;
    try {
      await File(tempPath).writeAsBytes(extractedDb, flush: true);
      tempDb = await openDatabase(tempPath, readOnly: true);

      final integrity = await tempDb.rawQuery('PRAGMA integrity_check');
      final integrityVal =
          integrity.isNotEmpty ? integrity.first.values.first.toString() : '';
      if (integrityVal.toLowerCase() != 'ok') {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'SQLite integrity check failed.',
        );
      }

      final tables = await tempDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final tableNames =
          tables.map((r) => (r['name'] ?? '').toString().toUpperCase()).toSet();
      if (!tableNames.contains('CATEGORY') || !tableNames.contains('EXPENSE')) {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'Missing required expense tables in backup.',
        );
      }

      metadata ??= BackupMetadata(
        appName: 'Track Mate',
        schemaVersion: 5,
        createdAt: '',
        tableCounts: await _collectTableCounts(tempDb),
        checksumSha256: sha256.convert(extractedDb).toString(),
      );

      return BackupValidationResult(
        isValid: true,
        metadata: metadata,
        dbBytes: extractedDb,
        preferencesJson: preferencesJson,
        diaryRecoveryJson: diaryRecoveryJson,
        avatarFileName: avatarFileName,
        avatarBytes: avatarBytes,
      );
    } catch (e) {
      return BackupValidationResult(
        isValid: false,
        errorMessage: 'Unable to validate backup database: $e',
      );
    } finally {
      try {
        await tempDb?.close();
      } catch (_) {}
      try {
        final tempFile = File(tempPath);
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
    }
  }

  bool _hasSqliteHeader(Uint8List bytes) {
    if (bytes.length < 16) return false;
    final header = utf8.decode(bytes.sublist(0, 15), allowMalformed: true);
    return header == 'SQLite format 3';
  }

  /// Safely restores [rawBytes] using a temporary pre-restore safety backup
  /// and rolls back automatically if database replacement or re-init fails.
  Future<BackupMetadata?> restoreFromBackupBytes(Uint8List rawBytes) async {
    final validation = await validateBackupBytes(rawBytes);
    return restoreFromValidationResult(validation);
  }

  /// Safely restores a pre-validated [BackupValidationResult] (database,
  /// preferences, profile image, and diary recovery bundle) with full rollback.
  Future<BackupMetadata?> restoreFromValidationResult(
    BackupValidationResult validation,
  ) async {
    return LocalAutoBackupService.instance.pauseDuring(() async {
      if (!validation.isValid || validation.dbBytes == null) {
        throw BackupException(
          validation.errorMessage ?? 'Invalid backup file.',
        );
      }

      final dbPath = await getDatabaseFilePath();
      final dbFile = File(dbPath);
      final safetyPath = '$dbPath.pre_restore.bak';
      final safetyFile = File(safetyPath);

      final prefs = await SharedPreferences.getInstance();
      final prefsSnapshot = <String, Object?>{};
      for (final key in _restorablePrefKeys) {
        if (prefs.containsKey(key)) {
          prefsSnapshot[key] = prefs.get(key);
        }
      }

      try {
        await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      } catch (_) {}

      if (await dbFile.exists()) {
        await dbFile.copy(safetyPath);
      }

      try {
        await db.close();
      } catch (_) {}

      try {
        for (final suffix in ['-wal', '-shm', '-journal']) {
          final sidecar = File('$dbPath$suffix');
          if (await sidecar.exists()) {
            await sidecar.delete();
          }
        }

        await dbFile.writeAsBytes(validation.dbBytes!, flush: true);
        await initDatabase();

        if (validation.preferencesJson != null) {
          await _restorePreferencesAndFiles(
            prefs: prefs,
            prefsJson: validation.preferencesJson!,
            avatarFileName: validation.avatarFileName,
            avatarBytes: validation.avatarBytes,
          );
        }

        if (validation.diaryRecoveryJson != null) {
          await DiaryCryptoService()
              .importRecoveryBundle(validation.diaryRecoveryJson!);
        }

        if (await safetyFile.exists()) {
          await safetyFile.delete();
        }
        return validation.metadata;
      } catch (e) {
        // Automatic rollback to preserve existing user data
        try {
          if (await safetyFile.exists()) {
            await safetyFile.copy(dbPath);
            await safetyFile.delete();
          }
          await _restorePrefSnapshot(prefs, prefsSnapshot);
          await initDatabase();
        } catch (_) {}
        throw BackupException(
            'Restore failed and previous data was preserved: $e');
      }
    });
  }

  Future<void> _restorePreferencesAndFiles({
    required SharedPreferences prefs,
    required Map<String, dynamic> prefsJson,
    required String? avatarFileName,
    required Uint8List? avatarBytes,
  }) async {
    for (final key in _restorablePrefKeys) {
      if (key == 'profile_image_path') continue;
      if (!prefsJson.containsKey(key) || prefsJson[key] == null) {
        await prefs.remove(key);
        continue;
      }
      final val = prefsJson[key];
      if (val is bool) {
        await prefs.setBool(key, val);
      } else if (val is int) {
        await prefs.setInt(key, val);
      } else if (val is double) {
        await prefs.setDouble(key, val);
      } else if (val is String) {
        await prefs.setString(key, val);
      }
    }

    final expectedArchiveAvatar = prefsJson['avatarArchivePath']?.toString();
    if (expectedArchiveAvatar != null &&
        expectedArchiveAvatar == avatarFileName &&
        avatarBytes != null &&
        avatarBytes.isNotEmpty) {
      final dbDir = await getDatabasesPath();
      final appDir = Directory(dbDir).parent;
      final ext = p.extension(avatarFileName!).isNotEmpty
          ? p.extension(avatarFileName)
          : '.jpg';
      final destPath = p.join(
        appDir.path,
        'profile_avatar_restored_${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      await File(destPath).writeAsBytes(avatarBytes, flush: true);
      await prefs.setString('profile_image_path', destPath);
    } else {
      await prefs.remove('profile_image_path');
    }
  }

  Future<void> _restorePrefSnapshot(
    SharedPreferences prefs,
    Map<String, Object?> snapshot,
  ) async {
    for (final key in _restorablePrefKeys) {
      final val = snapshot[key];
      if (val == null) {
        await prefs.remove(key);
      } else if (val is bool) {
        await prefs.setBool(key, val);
      } else if (val is int) {
        await prefs.setInt(key, val);
      } else if (val is double) {
        await prefs.setDouble(key, val);
      } else if (val is String) {
        await prefs.setString(key, val);
      }
    }
  }

  Future<bool> hasExistingUserData() async {
    for (final table in [
      'EXPENSE',
      'BUDGET',
      'WORKOUT',
      'WORKOUT_LOG',
      'DIARY_ENTRY',
      'QUICK_NOTE',
      'REMINDER',
    ]) {
      try {
        final res = await db.rawQuery('SELECT COUNT(*) AS C FROM $table');
        final count = (res.first['C'] as num?)?.toInt() ?? 0;
        if (count > 0) return true;
      } catch (_) {}
    }
    return false;
  }

  /// Exports a portable `.tmbk` backup via the system file picker.
  /// Returns `true` if saved, `false` if cancelled by the user.
  Future<bool> exportToPhoneStorage() async {
    final bytes = await createPortableBackupBytes();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final savedPath = await FilePicker.saveFile(
      dialogTitle: 'Export Track Mate Backup',
      fileName: 'track_mate_backup_$stamp.$backupFileExtension',
      bytes: bytes,
    );
    return savedPath != null;
  }

  /// Picks a `.tmbk` or `.db` file via the system file picker and validates it.
  /// Returns `null` if the user cancels the picker.
  Future<BackupValidationResult?> pickAndValidateFromPhoneStorage() async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final bytes = await file.xFile.readAsBytes();
    return validateBackupBytes(bytes);
  }
}
