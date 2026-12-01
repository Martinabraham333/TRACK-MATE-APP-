import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_bloc_refresher.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DASHBOARD/main_dashboard.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';

class WelcomeRestorePage extends StatefulWidget {
  const WelcomeRestorePage({super.key});

  @override
  State<WelcomeRestorePage> createState() => _WelcomeRestorePageState();
}

class _WelcomeRestorePageState extends State<WelcomeRestorePage> {
  bool _busy = false;
  String? _busyMessage;

  Future<void> _proceedToApp() async {
    await BackupService.instance.markWelcomeRestoreCompleted();
    if (!mounted) return;
    final setupDone =
        ProfileProvider.maybeOf(context)?.profile.setupCompleted ?? false;
    final Widget destination = setupDone
        ? const MainDashboard()
        : const ProfilePage(isOnboarding: true);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  Future<bool> _confirmRestore(
    BackupPayload payload, {
    required String sourceLabel,
    DateTime? modifiedTime,
  }) async {
    final when = DateFormat('MMM dd, yyyy • hh:mm a')
        .format(modifiedTime ?? payload.exportedAt);
    final summary =
        'Restore your data from $sourceLabel ($when)?\n\n'
        'This backup contains ${payload.expenseCount} expenses, '
        '${payload.budgetCount} budgets, ${payload.workoutCount} workouts, '
        '${payload.diaryCount} diary entries, ${payload.noteCount} notes, and '
        '${payload.reminderCount} reminders.\n\n'
        'Any current starter data will be replaced.';
    final confirmed = await yes_or_no_alert(
      context,
      'Confirm Restore',
      summary,
    );
    return confirmed == true;
  }

  Future<void> _restoreFromGoogleDrive() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyMessage = 'Connecting to Google Drive...';
    });
    try {
      await BackupService.instance.connectGoogleAccount();
      final info = await BackupService.instance.fetchGoogleDriveBackup(
        interactive: true,
      );
      if (!mounted) return;
      if (info == null) {
        alertBoxMessage(
          context,
          'No Track Mate backup was found in your Google Drive. You can import a local backup or Start Fresh.',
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
      await _proceedToApp();
    } catch (e) {
      if (!mounted) return;
      alertBoxMessage(
        context,
        'Could not restore from Google Drive. You can import a local backup or Start Fresh.\n\nDetails: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  Future<void> _importLocalBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyMessage = 'Reading local backup...';
    });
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
      await _proceedToApp();
    } catch (e) {
      if (!mounted) return;
      alertBoxMessage(context, 'Could not import backup file: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Stack(
          children: [
            ResponsiveBody(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: colors.heroGradient,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Icon(
                          Icons.restore_rounded,
                          color: colors.accent,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Welcome Back!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Would you like to restore your previous expenses?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 30),
                    FintechCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: _busy ? null : _restoreFromGoogleDrive,
                            icon: const Icon(Icons.cloud_download_rounded),
                            label: const Text('Restore from Google Drive'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.accent,
                              foregroundColor: colors.surface,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _importLocalBackup,
                            icon: const Icon(Icons.file_open_rounded),
                            label: const Text('Import from Local Backup'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              side: BorderSide(color: colors.border),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _busy ? null : _proceedToApp,
                            style: TextButton.styleFrom(
                              foregroundColor: colors.textSecondary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Start Fresh',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Google Drive connection is completely optional. You can back up or restore anytime in Settings.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 12,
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
      ),
    );
  }
}
