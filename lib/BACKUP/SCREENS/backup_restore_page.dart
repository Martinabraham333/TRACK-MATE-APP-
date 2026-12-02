import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_bloc_reloader.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class BackupRestorePage extends StatefulWidget {
  const BackupRestorePage({super.key});

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
  BackupPreferences _prefs = const BackupPreferences();
  bool _loading = true;
  bool _busy = false;
  String _busyLabel = '';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final loaded = await BackupPreferencesService.instance.load();
    if (!mounted) return;
    setState(() {
      _prefs = loaded;
      _loading = false;
    });
  }

  String _formatLastBackup() {
    final raw = _prefs.lastBackupAt;
    if (raw == null || raw.isEmpty) return 'No backups yet';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final formatted = DateFormat('MMM dd, yyyy • hh:mm a').format(dt);
    final src = _prefs.lastBackupSource;
    return src != null ? '$formatted ($src)' : formatted;
  }

  Future<void> _runBusy(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await action();
    } on BackupException catch (e) {
      if (mounted) alertBoxMessage(context, e.message);
    } catch (e) {
      if (mounted) alertBoxMessage(context, 'Operation failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
        });
      }
      await _loadPrefs();
    }
  }

  Future<void> _toggleAutoLocalBackup(bool value) async {
    await LocalAutoBackupService.instance.setEnabled(value);
    await _loadPrefs();
  }

  Future<void> _pickLocalBackupFolder() async {
    await _runBusy('Selecting backup folder...', () async {
      final selected = await LocalAutoBackupService.instance.pickBackupFolder();
      if (!selected || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Automatic local backup folder updated'),
        ),
      );
    });
  }

  Future<void> _syncAutoLocalNow() async {
    await _runBusy('Updating local backup...', () async {
      final ok =
          await LocalAutoBackupService.instance.runBackupIfNeeded(force: true);
      if (!mounted) return;
      if (!ok) {
        final err = LocalAutoBackupService.instance.lastErrorNotifier.value;
        if (err != null) throw BackupException(err);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local auto-backup is up to date')),
      );
    });
  }

  Future<void> _exportToPhone() async {
    await _runBusy('Exporting portable backup...', () async {
      final saved = await DatabaseBackupManager.instance.exportToPhoneStorage();
      if (!saved || !mounted) return;
      await BackupPreferencesService.instance.markLastBackup('Phone Storage');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup exported to phone storage')),
      );
    });
  }

  Future<void> _restoreFromPhone() async {
    await _runBusy('Validating selected backup...', () async {
      final result = await DatabaseBackupManager.instance
          .pickAndValidateFromPhoneStorage();
      if (result == null) return; // User cancelled picker
      if (!result.isValid || result.dbBytes == null) {
        throw BackupException(
          result.errorMessage ?? 'Selected file is not a valid backup.',
        );
      }
      if (!mounted) return;

      final count = result.metadata?.totalRecords ?? 0;
      final confirm = await yes_or_no_alert(
        context,
        'Restore from Phone Storage',
        'Validated backup ($count records). Restoring will overwrite your current database after creating a temporary safety backup. Continue?',
      );
      if (confirm != true || !mounted) return;

      await DatabaseBackupManager.instance
          .restoreFromValidationResult(result);
      if (!mounted) return;
      await reloadAllAppBlocs(context);
      if (!mounted) return;
      final hasDiaryRecovery = result.diaryRecoveryJson != null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hasDiaryRecovery
                ? 'All app data restored! Enter your Diary passcode in Personal Diary to unlock entries.'
                : 'All app data restored successfully from phone storage',
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          'Backup & Restore',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colors.accent))
          : ResponsiveBody(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FintechCard(
                          gradient: colors.heroGradient,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: colors.accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  Icons.backup_rounded,
                                  color: colors.accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Last Successful Backup',
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _formatLastBackup(),
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Automatic Local Backup',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FintechCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Material(
                                type: MaterialType.transparency,
                                child: SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  value: _prefs.autoLocalBackupEnabled,
                                  activeTrackColor: colors.accent,
                                  title: Text(
                                    'Auto-Backup on Database Changes',
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Automatically updates ${LocalAutoBackupService.latestBackupFileName} outside private app storage after edits.',
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onChanged:
                                      _busy ? null : _toggleAutoLocalBackup,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Divider(color: colors.border, height: 1),
                              const SizedBox(height: 12),
                              Text(
                                'Destination Folder',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _prefs.localBackupFolderLabel ??
                                    'Downloads/TrackMate (Default on Android 10+)',
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              ValueListenableBuilder<String?>(
                                valueListenable: LocalAutoBackupService
                                    .instance.lastErrorNotifier,
                                builder: (context, err, _) {
                                  if (err == null || err.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                      err,
                                      style: TextStyle(
                                        color: colors.danger,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _busy
                                          ? null
                                          : _pickLocalBackupFolder,
                                      icon: Icon(
                                        Icons.create_new_folder_rounded,
                                        color: colors.accentCyan,
                                      ),
                                      label: Text(
                                        'Select Folder',
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        side: BorderSide(color: colors.border),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed:
                                          (_busy || !_prefs.autoLocalBackupEnabled)
                                              ? null
                                              : _syncAutoLocalNow,
                                      icon: Icon(
                                        Icons.sync_rounded,
                                        color: colors.accent,
                                      ),
                                      label: Text(
                                        'Update Now',
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        side: BorderSide(color: colors.border),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Phone Storage Backup',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FintechCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export a portable .tmbk backup containing your complete SQLite database and metadata, or restore from an existing file.',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 14),
                              CustomButton(
                                title: 'Export to Phone Storage',
                                width: double.infinity,
                                ontap: _busy ? () {} : _exportToPhone,
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _busy ? null : _restoreFromPhone,
                                  icon: Icon(
                                    Icons.folder_open_rounded,
                                    color: colors.warning,
                                  ),
                                  label: Text(
                                    'Restore from Phone Storage',
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    side: BorderSide(color: colors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_busy)
                    Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      child: Center(
                        child: FintechCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: colors.accent),
                              const SizedBox(height: 14),
                              Text(
                                _busyLabel,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
