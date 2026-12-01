import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_bloc_refresher.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class BackupRestorePage extends StatefulWidget {
  const BackupRestorePage({super.key});

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
  BackupSettings _settings = const BackupSettings();
  bool _loading = true;
  bool _busy = false;
  String? _busyMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await BackupService.instance.loadSettings();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _loading = false;
    });
  }

  Future<void> _runBusy(String message, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyMessage = message;
    });
    try {
      await action();
    } finally {
      await _load();
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  Future<bool> _confirmRestore(
    BackupPayload payload, {
    required String sourceLabel,
    DateTime? modifiedTime,
  }) async {
    final when = DateFormat('MMM dd, yyyy • hh:mm a')
        .format(modifiedTime ?? payload.exportedAt);
    final summary =
        'Restore from $sourceLabel ($when)?\n\n'
        'This backup contains ${payload.expenseCount} expenses, '
        '${payload.budgetCount} budgets, ${payload.workoutCount} workouts, '
        '${payload.diaryCount} diary entries, ${payload.noteCount} notes, and '
        '${payload.reminderCount} reminders.\n\n'
        'Restoring will replace your current local data. This cannot be undone.';
    final confirmed = await yes_or_no_alert(
      context,
      'Confirm Restore',
      summary,
    );
    return confirmed == true;
  }

  Future<void> _connectGoogle() async {
    await _runBusy('Connecting Google account...', () async {
      try {
        await BackupService.instance.connectGoogleAccount();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google account connected')),
        );
      } catch (e) {
        if (!mounted) return;
        alertBoxMessage(
          context,
          'Could not connect Google account. Ensure Google Play Services and OAuth configuration are available.\n\nDetails: $e',
        );
      }
    });
  }

  Future<void> _disconnectGoogle() async {
    final confirm = await yes_or_no_alert(
      context,
      'Disconnect Google Account',
      'Disconnecting your Google account will also turn off automatic backups. Your local data will remain untouched.',
    );
    if (confirm != true) return;
    await _runBusy('Disconnecting Google account...', () async {
      await BackupService.instance.disconnectGoogleAccount();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Google account disconnected')),
      );
    });
  }

  Future<void> _toggleAutoBackup(bool enabled) async {
    if (enabled && !_settings.googleConnected) {
      alertBoxMessage(
        context,
        'Connect your Google account first if you want to enable automatic backups.',
      );
      return;
    }
    final updated = _settings.copyWith(autoBackupEnabled: enabled);
    setState(() => _settings = updated);
    await BackupService.instance.saveSettings(updated);
  }

  Future<void> _backupNow() async {
    if (!_settings.googleConnected) {
      alertBoxMessage(
        context,
        'Connect your Google account first, or use Export Local Backup below.',
      );
      return;
    }
    await _runBusy('Uploading backup to Google Drive...', () async {
      try {
        await BackupService.instance.backupNowToGoogleDrive(interactive: true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup uploaded to Google Drive')),
        );
      } catch (e) {
        if (!mounted) return;
        alertBoxMessage(context, 'Google Drive backup failed: $e');
      }
    });
  }

  Future<void> _restoreFromGoogleDrive() async {
    if (!_settings.googleConnected) {
      alertBoxMessage(
        context,
        'Connect your Google account first to restore from Google Drive.',
      );
      return;
    }
    await _runBusy('Checking Google Drive backup...', () async {
      try {
        final info = await BackupService.instance.fetchGoogleDriveBackup(
          interactive: true,
        );
        if (!mounted) return;
        if (info == null) {
          alertBoxMessage(
            context,
            'No Track Mate backup was found in your Google Drive.',
          );
          return;
        }
        final ok = await _confirmRestore(
          info.payload,
          sourceLabel: 'Google Drive',
          modifiedTime: info.modifiedTime,
        );
        if (!ok || !mounted) return;

        await BackupService.instance.restoreDatabasePayload(info.payload);
        if (!mounted) return;
        await refreshAllDataAfterRestore(context);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data restored successfully from Google Drive'),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        alertBoxMessage(context, 'Google Drive restore failed: $e');
      }
    });
  }

  Future<void> _exportLocal() async {
    await _runBusy('Exporting local backup...', () async {
      try {
        final savedPath = await BackupService.instance.exportLocalBackup();
        if (!mounted) return;
        if (savedPath == null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Local backup exported successfully')),
        );
      } catch (e) {
        if (!mounted) return;
        alertBoxMessage(context, 'Failed to export local backup: $e');
      }
    });
  }

  Future<void> _importLocal() async {
    await _runBusy('Reading backup file...', () async {
      try {
        final payload = await BackupService.instance.pickLocalBackup();
        if (!mounted || payload == null) return;

        final ok = await _confirmRestore(
          payload,
          sourceLabel: 'Local Backup',
        );
        if (!ok || !mounted) return;

        await BackupService.instance.restoreDatabasePayload(payload);
        if (!mounted) return;
        await refreshAllDataAfterRestore(context);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data restored successfully from local backup'),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        alertBoxMessage(context, 'Could not import backup file: $e');
      }
    });
  }

  String _formatLastBackup() {
    final dt = _settings.lastBackupAt;
    if (dt == null) return 'No successful backup yet';
    final formatted = DateFormat('MMM dd, yyyy • hh:mm a').format(dt);
    final source = switch (_settings.lastBackupSource) {
      'google_drive' => 'Google Drive',
      'local' => 'Local File',
      _ => 'Backup',
    };
    return '$formatted ($source)';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = AppResponsive.horizontalPadding(width);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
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
          : Stack(
              children: [
                ResponsiveBody(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      8,
                      horizontalPad,
                      28,
                    ),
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
                                  Icons.cloud_done_rounded,
                                  color: colors.accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Last Successful Backup',
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _formatLastBackup(),
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 12.5,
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
                          'Google Drive (Optional)',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FintechCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: (_settings.googleConnected
                                              ? colors.accent
                                              : colors.textSecondary)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.account_circle_rounded,
                                      color: _settings.googleConnected
                                          ? colors.accent
                                          : colors.textSecondary,
                                      size: 21,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _settings.googleConnected
                                              ? (_settings.googleDisplayName ??
                                                  'Connected')
                                              : 'Google Account Not Connected',
                                          style: TextStyle(
                                            color: colors.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _settings.googleConnected
                                              ? (_settings.googleEmail ??
                                                  'Connected to Drive app data')
                                              : 'Optional: Connect only if you want cloud backups',
                                          style: TextStyle(
                                            color: colors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _settings.googleConnected
                                        ? _disconnectGoogle
                                        : _connectGoogle,
                                    child: Text(
                                      _settings.googleConnected
                                          ? 'Disconnect'
                                          : 'Connect',
                                      style: TextStyle(
                                        color: _settings.googleConnected
                                            ? colors.danger
                                            : colors.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Divider(color: colors.border, height: 22),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Automatic Backup',
                                          style: TextStyle(
                                            color: colors.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'OFF by default. Only backs up when enabled and connected.',
                                          style: TextStyle(
                                            color: colors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: _settings.autoBackupEnabled,
                                    activeTrackColor: colors.accent,
                                    onChanged: _toggleAutoBackup,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _settings.googleConnected
                                          ? _backupNow
                                          : null,
                                      icon: const Icon(
                                        Icons.backup_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Backup Now'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colors.accent,
                                        foregroundColor: colors.surface,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _settings.googleConnected
                                          ? _restoreFromGoogleDrive
                                          : null,
                                      icon: const Icon(
                                        Icons.cloud_download_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Restore'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: colors.textPrimary,
                                        side: BorderSide(color: colors.border),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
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
                          'Local Backup',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FintechCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export all expenses, budgets, workouts, diary entries, notes, and reminders to a local JSON file, or import a saved backup.',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _exportLocal,
                                      icon: const Icon(
                                        Icons.upload_file_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Export Local'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colors.accentCyan,
                                        foregroundColor: colors.surface,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _importLocal,
                                      icon: const Icon(
                                        Icons.file_open_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Import Local'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: colors.textPrimary,
                                        side: BorderSide(color: colors.border),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_busy)
                  Container(
                    color: Colors.black.withValues(alpha: 0.45),
                    child: Center(
                      child: FintechCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 20,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: colors.accent),
                            const SizedBox(height: 14),
                            Text(
                              _busyMessage ?? 'Please wait...',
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
    );
  }
}
