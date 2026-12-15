import 'dart:typed_data';

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);

  @override
  String toString() => message;
}

class BackupMetadata {
  final String appName;
  final int backupFormatVersion;
  final int schemaVersion;
  final String createdAt;
  final Map<String, int> tableCounts;
  final String checksumSha256;
  final Map<String, String> bundleFilesSha256;

  const BackupMetadata({
    required this.appName,
    this.backupFormatVersion = 1,
    required this.schemaVersion,
    required this.createdAt,
    required this.tableCounts,
    required this.checksumSha256,
    this.bundleFilesSha256 = const {},
  });

  int get totalRecords =>
      tableCounts.values.fold<int>(0, (sum, count) => sum + count);

  Map<String, dynamic> toJson() => {
        'appName': appName,
        'backupFormatVersion': backupFormatVersion,
        'schemaVersion': schemaVersion,
        'createdAt': createdAt,
        'tableCounts': tableCounts,
        'checksumSha256': checksumSha256,
        if (bundleFilesSha256.isNotEmpty)
          'bundleFilesSha256': bundleFilesSha256,
      };

  factory BackupMetadata.fromJson(Map<String, dynamic> json) {
    final rawCounts = json['tableCounts'] as Map<String, dynamic>? ?? {};
    final rawHashes = json['bundleFilesSha256'] as Map<String, dynamic>? ?? {};
    return BackupMetadata(
      appName: (json['appName'] ?? 'Thaalam Life Tracker').toString(),
      backupFormatVersion:
          (json['backupFormatVersion'] as num?)?.toInt() ?? 1,
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      createdAt: (json['createdAt'] ?? '').toString(),
      tableCounts: rawCounts.map(
        (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
      ),
      checksumSha256: (json['checksumSha256'] ?? '').toString(),
      bundleFilesSha256: rawHashes.map(
        (k, v) => MapEntry(k, v.toString()),
      ),
    );
  }
}

class BackupPreferences {
  final bool autoLocalBackupEnabled;
  final String? localBackupFolderUri;
  final String? localBackupFolderLabel;
  final String? lastLocalBackupChecksum;
  final bool autoDriveBackupEnabled;
  final String? lastDriveBackupChecksum;
  final String? driveLatestFileId;
  final String? lastBackupAt;
  final String? lastBackupSource;
  final bool restorePromptHandled;

  const BackupPreferences({
    this.autoLocalBackupEnabled = true,
    this.localBackupFolderUri,
    this.localBackupFolderLabel,
    this.lastLocalBackupChecksum,
    this.autoDriveBackupEnabled = false,
    this.lastDriveBackupChecksum,
    this.driveLatestFileId,
    this.lastBackupAt,
    this.lastBackupSource,
    this.restorePromptHandled = false,
  });

  BackupPreferences copyWith({
    bool? autoLocalBackupEnabled,
    String? localBackupFolderUri,
    String? localBackupFolderLabel,
    bool clearLocalBackupFolder = false,
    String? lastLocalBackupChecksum,
    bool? autoDriveBackupEnabled,
    String? lastDriveBackupChecksum,
    String? driveLatestFileId,
    String? lastBackupAt,
    String? lastBackupSource,
    bool? restorePromptHandled,
  }) {
    return BackupPreferences(
      autoLocalBackupEnabled:
          autoLocalBackupEnabled ?? this.autoLocalBackupEnabled,
      localBackupFolderUri: clearLocalBackupFolder
          ? null
          : (localBackupFolderUri ?? this.localBackupFolderUri),
      localBackupFolderLabel: clearLocalBackupFolder
          ? null
          : (localBackupFolderLabel ?? this.localBackupFolderLabel),
      lastLocalBackupChecksum:
          lastLocalBackupChecksum ?? this.lastLocalBackupChecksum,
      autoDriveBackupEnabled:
          autoDriveBackupEnabled ?? this.autoDriveBackupEnabled,
      lastDriveBackupChecksum:
          lastDriveBackupChecksum ?? this.lastDriveBackupChecksum,
      driveLatestFileId: driveLatestFileId ?? this.driveLatestFileId,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastBackupSource: lastBackupSource ?? this.lastBackupSource,
      restorePromptHandled:
          restorePromptHandled ?? this.restorePromptHandled,
    );
  }
}

class BackupValidationResult {
  final bool isValid;
  final String? errorMessage;
  final BackupMetadata? metadata;
  final Uint8List? dbBytes;
  final Map<String, dynamic>? preferencesJson;
  final Map<String, dynamic>? diaryRecoveryJson;
  final String? avatarFileName;
  final Uint8List? avatarBytes;

  const BackupValidationResult({
    required this.isValid,
    this.errorMessage,
    this.metadata,
    this.dbBytes,
    this.preferencesJson,
    this.diaryRecoveryJson,
    this.avatarFileName,
    this.avatarBytes,
  });
}
