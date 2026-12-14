import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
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
  static const String _dataFileName = 'firestore_data.json';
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

  Future<Uint8List> createPortableBackupBytes() async {
    final bundle = await createPortableBackupBundle();
    return bundle.bytes;
  }

  Future<PortableBackupBundle> createPortableBackupBundle() async {
    final dbService = FirebaseDatabaseService.instance;
    if (dbService.maybeUid == null) {
      throw const BackupException('Sign in to create a backup.');
    }

    final Map<String, List<Map<String, dynamic>>> collectionsData = {};
    final Map<String, int> tableCounts = {};

    for (final colName in FirebaseDatabaseService.allCollections) {
      final snap = await dbService.collection(colName).get();
      final docs = snap.docs.map((d) => d.data()).toList();
      collectionsData[colName] = docs;
      tableCounts[colName] = docs.length;
    }

    final dataJsonBytes =
        Uint8List.fromList(utf8.encode(jsonEncode(collectionsData)));
    final dbSha256 = sha256.convert(dataJsonBytes).toString();

    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> prefsMap = {};
    for (final key in _restorablePrefKeys) {
      if (prefs.containsKey(key)) {
        prefsMap[key] = prefs.get(key);
      }
    }

    final archive = Archive();
    archive.addFile(
      ArchiveFile(_dataFileName, dataJsonBytes.length, dataJsonBytes),
    );

    final prefsBytes = Uint8List.fromList(utf8.encode(jsonEncode(prefsMap)));
    archive.addFile(
      ArchiveFile(_preferencesFileName, prefsBytes.length, prefsBytes),
    );

    final diaryBackup = await DiaryCryptoService().exportRecoveryBundle();
    if (diaryBackup != null) {
      final diaryBytes =
          Uint8List.fromList(utf8.encode(jsonEncode(diaryBackup)));
      archive.addFile(
        ArchiveFile(_diaryRecoveryFileName, diaryBytes.length, diaryBytes),
      );
    }

    final avatarPath = prefs.getString('profile_image_path');
    if (avatarPath != null && avatarPath.isNotEmpty) {
      final avatarFile = File(avatarPath);
      if (await avatarFile.exists()) {
        final avatarBytes = await avatarFile.readAsBytes();
        final fileName = p.basename(avatarPath);
        archive.addFile(
          ArchiveFile('$_filesPrefix$fileName', avatarBytes.length, avatarBytes),
        );
      }
    }

    final metadata = BackupMetadata(
      appName: 'Track Mate',
      backupFormatVersion: 2,
      schemaVersion: 10,
      createdAt: DateTime.now().toIso8601String(),
      tableCounts: tableCounts,
      checksumSha256: dbSha256,
    );
    final metaBytes =
        Uint8List.fromList(utf8.encode(jsonEncode(metadata.toJson())));
    archive.addFile(
      ArchiveFile(_metadataFileName, metaBytes.length, metaBytes),
    );

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw const BackupException('Failed to encode backup archive.');
    }
    return PortableBackupBundle(
      bytes: Uint8List.fromList(encoded),
      dbSha256: dbSha256,
    );
  }

  Future<bool> exportToPhoneStorage() async {
    final bytes = await createPortableBackupBytes();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'track_mate_backup_$timestamp.$backupFileExtension';

    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Save Track Mate Backup',
      fileName: fileName,
      bytes: bytes,
    );
    return savedUri != null;
  }

  Future<BackupValidationResult?> pickAndValidateFromPhoneStorage() async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final path = file.path;
    if (path == null || path.isEmpty) {
      return const BackupValidationResult(
        isValid: false,
        errorMessage: 'Unable to read selected backup file.',
      );
    }
    final bytes = await File(path).readAsBytes();
    return validateBackupBytes(bytes);
  }

  Future<BackupValidationResult> validateBackupBytes(Uint8List bytes) async {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      ArchiveFile? dataFile;
      ArchiveFile? metaFile;
      ArchiveFile? prefsFile;
      ArchiveFile? diaryFile;
      ArchiveFile? avatarFile;

      for (final file in archive.files) {
        if (!file.isFile) continue;
        if (file.name == _dataFileName) {
          dataFile = file;
        } else if (file.name == _metadataFileName) {
          metaFile = file;
        } else if (file.name == _preferencesFileName) {
          prefsFile = file;
        } else if (file.name == _diaryRecoveryFileName) {
          diaryFile = file;
        } else if (file.name.startsWith(_filesPrefix)) {
          avatarFile = file;
        }
      }

      if (dataFile == null || metaFile == null) {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'Invalid or legacy backup file format.',
        );
      }

      final dataBytes = Uint8List.fromList(dataFile.content as List<int>);
      final actualSha = sha256.convert(dataBytes).toString();
      final metadata = BackupMetadata.fromJson(
        jsonDecode(utf8.decode(metaFile.content as List<int>))
            as Map<String, dynamic>,
      );

      if (metadata.checksumSha256 != actualSha) {
        return const BackupValidationResult(
          isValid: false,
          errorMessage: 'Backup checksum verification failed.',
        );
      }

      Map<String, dynamic>? prefsJson;
      if (prefsFile != null) {
        prefsJson = jsonDecode(utf8.decode(prefsFile.content as List<int>))
            as Map<String, dynamic>;
      }

      Map<String, dynamic>? diaryJson;
      if (diaryFile != null) {
        diaryJson = jsonDecode(utf8.decode(diaryFile.content as List<int>))
            as Map<String, dynamic>;
      }

      return BackupValidationResult(
        isValid: true,
        metadata: metadata,
        dbBytes: dataBytes,
        preferencesJson: prefsJson,
        diaryRecoveryJson: diaryJson,
        avatarFileName:
            avatarFile != null ? p.basename(avatarFile.name) : null,
        avatarBytes: avatarFile != null
            ? Uint8List.fromList(avatarFile.content as List<int>)
            : null,
      );
    } catch (e) {
      return BackupValidationResult(
        isValid: false,
        errorMessage: 'Backup validation failed: $e',
      );
    }
  }

  Future<void> restoreFromValidationResult(
    BackupValidationResult result,
  ) async {
    if (!result.isValid || result.dbBytes == null) {
      throw BackupException(
        result.errorMessage ?? 'Cannot restore invalid backup.',
      );
    }

    final dbService = FirebaseDatabaseService.instance;
    if (dbService.maybeUid == null) {
      throw const BackupException('Sign in before restoring backup data.');
    }

    final decoded =
        jsonDecode(utf8.decode(result.dbBytes!)) as Map<String, dynamic>;
    await dbService.clearAllUserData();

    for (final entry in decoded.entries) {
      final colName = entry.key;
      final rows = (entry.value as List<dynamic>? ?? []);
      if (rows.isEmpty) continue;

      final colRef = dbService.collection(colName);
      var batch = dbService.firestore.batch();
      int count = 0;

      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final docId = _resolveDocId(colName, row) ??
            DateTime.now().microsecondsSinceEpoch.toString();
        batch.set(colRef.doc(docId), row);
        count++;
        if (count >= 400) {
          await batch.commit();
          batch = dbService.firestore.batch();
          count = 0;
        }
      }
      if (count > 0) {
        await batch.commit();
      }
    }

    if (result.preferencesJson != null) {
      final prefs = await SharedPreferences.getInstance();
      for (final entry in result.preferencesJson!.entries) {
        final val = entry.value;
        if (val is bool) {
          await prefs.setBool(entry.key, val);
        } else if (val is int) {
          await prefs.setInt(entry.key, val);
        } else if (val is double) {
          await prefs.setDouble(entry.key, val);
        } else if (val is String) {
          await prefs.setString(entry.key, val);
        }
      }
    }

    if (result.avatarBytes != null && result.avatarFileName != null) {
      final docsDir = await getApplicationDocumentsDirectory();
      final destPath = p.join(docsDir.path, result.avatarFileName!);
      await File(destPath).writeAsBytes(result.avatarBytes!, flush: true);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profile_image_path', destPath);
    }

    if (result.diaryRecoveryJson != null) {
      await DiaryCryptoService().importRecoveryBundle(result.diaryRecoveryJson!);
    }
  }

  String? _resolveDocId(String colName, Map<String, dynamic> row) {
    switch (colName) {
      case 'CATEGORY':
        return row['CATEG_ID']?.toString();
      case 'EXPENSE':
        return row['EXPENSE_ID']?.toString();
      case 'BUDGET':
        return row['BUDGET_ID']?.toString();
      case 'INCOME':
        return row['INCOME_ID']?.toString();
      case 'ACCOUNTS':
        return row['ACCOUNT_ID']?.toString();
      case 'WORKOUT':
        return row['WORKOUT_ID']?.toString();
      case 'WORKOUT_LOG':
        return row['LOG_ID']?.toString();
      case 'exercises':
      case 'workouts':
      case 'workout_details':
        return row['id']?.toString();
      case 'DIARY_ENTRY':
        return row['DATE']?.toString();
      case 'QUICK_NOTE':
        return row['NOTE_ID']?.toString();
      case 'REMINDER':
        return row['REMINDER_ID']?.toString();
      case 'RECYCLE_BIN':
        return row['BIN_ID']?.toString();
      default:
        return null;
    }
  }
}
