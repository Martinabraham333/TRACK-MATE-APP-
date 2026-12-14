import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';

class BackupPreferencesService {
  BackupPreferencesService._();
  static final BackupPreferencesService instance = BackupPreferencesService._();

  static const _keyAutoLocalEnabled = 'backup_auto_local_enabled';
  static const _keyLocalFolderUri = 'backup_local_folder_uri';
  static const _keyLocalFolderLabel = 'backup_local_folder_label';
  static const _keyLocalChecksum = 'backup_local_checksum';
  static const _keyAutoDriveEnabled = 'backup_auto_drive_enabled';
  static const _keyDriveChecksum = 'backup_drive_checksum';
  static const _keyDriveLatestFileId = 'backup_drive_latest_file_id';
  static const _keyLastBackupAt = 'backup_last_backup_at';
  static const _keyLastBackupSource = 'backup_last_backup_source';
  static const _keyRestorePromptHandled = 'backup_restore_prompt_handled';

  Future<BackupPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    final folderUri = prefs.getString(_keyLocalFolderUri);
    final folderLabel = prefs.getString(_keyLocalFolderLabel);
    final checksum = prefs.getString(_keyLocalChecksum);
    final driveChecksum = prefs.getString(_keyDriveChecksum);
    final driveFileId = prefs.getString(_keyDriveLatestFileId);
    return BackupPreferences(
      autoLocalBackupEnabled: prefs.getBool(_keyAutoLocalEnabled) ?? true,
      localBackupFolderUri:
          (folderUri != null && folderUri.trim().isNotEmpty) ? folderUri : null,
      localBackupFolderLabel:
          (folderLabel != null && folderLabel.trim().isNotEmpty)
              ? folderLabel
              : null,
      lastLocalBackupChecksum:
          (checksum != null && checksum.trim().isNotEmpty) ? checksum : null,
      autoDriveBackupEnabled: prefs.getBool(_keyAutoDriveEnabled) ?? false,
      lastDriveBackupChecksum:
          (driveChecksum != null && driveChecksum.trim().isNotEmpty)
              ? driveChecksum
              : null,
      driveLatestFileId:
          (driveFileId != null && driveFileId.trim().isNotEmpty)
              ? driveFileId
              : null,
      lastBackupAt: prefs.getString(_keyLastBackupAt),
      lastBackupSource: prefs.getString(_keyLastBackupSource),
      restorePromptHandled: prefs.getBool(_keyRestorePromptHandled) ?? false,
    );
  }

  Future<void> save(BackupPreferences value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoLocalEnabled, value.autoLocalBackupEnabled);
    await prefs.setBool(_keyAutoDriveEnabled, value.autoDriveBackupEnabled);
    await prefs.setBool(_keyRestorePromptHandled, value.restorePromptHandled);

    if (value.localBackupFolderUri != null) {
      await prefs.setString(_keyLocalFolderUri, value.localBackupFolderUri!);
    } else {
      await prefs.remove(_keyLocalFolderUri);
    }

    if (value.localBackupFolderLabel != null) {
      await prefs.setString(
        _keyLocalFolderLabel,
        value.localBackupFolderLabel!,
      );
    } else {
      await prefs.remove(_keyLocalFolderLabel);
    }

    if (value.lastLocalBackupChecksum != null) {
      await prefs.setString(_keyLocalChecksum, value.lastLocalBackupChecksum!);
    }
    if (value.lastDriveBackupChecksum != null) {
      await prefs.setString(_keyDriveChecksum, value.lastDriveBackupChecksum!);
    }
    if (value.driveLatestFileId != null) {
      await prefs.setString(_keyDriveLatestFileId, value.driveLatestFileId!);
    }

    if (value.lastBackupAt != null) {
      await prefs.setString(_keyLastBackupAt, value.lastBackupAt!);
    }
    if (value.lastBackupSource != null) {
      await prefs.setString(_keyLastBackupSource, value.lastBackupSource!);
    }
  }

  Future<void> markLastBackup(String source) async {
    final current = await load();
    await save(
      current.copyWith(
        lastBackupAt: DateTime.now().toIso8601String(),
        lastBackupSource: source,
      ),
    );
  }

  Future<void> markRestorePromptHandled() async {
    final current = await load();
    await save(current.copyWith(restorePromptHandled: true));
  }
}
