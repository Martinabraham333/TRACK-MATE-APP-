import 'package:flutter/material.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_bloc_reloader.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DASHBOARD/main_dashboard.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';

class WelcomeRestorePage extends StatefulWidget {
  const WelcomeRestorePage({super.key});

  @override
  State<WelcomeRestorePage> createState() => _WelcomeRestorePageState();
}

class _WelcomeRestorePageState extends State<WelcomeRestorePage> {
  bool _busy = false;
  String _busyLabel = '';

  Future<void> _proceedToApp() async {
    await BackupPreferencesService.instance.markRestorePromptHandled();
    if (!mounted) return;
    final setupDone =
        ProfileProvider.maybeOf(context)?.profile.setupCompleted ?? true;
    final Widget next = setupDone
        ? const MainDashboard()
        : const ProfilePage(isOnboarding: true);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => next),
    );
  }

  Future<void> _restoreFromPhone() async {
    setState(() {
      _busy = true;
      _busyLabel = 'Validating backup file...';
    });
    try {
      final result = await DatabaseBackupManager.instance
          .pickAndValidateFromPhoneStorage();
      if (result == null) return;
      if (!result.isValid || result.dbBytes == null) {
        throw BackupException(
          result.errorMessage ?? 'Selected file is not a valid backup.',
        );
      }
      await DatabaseBackupManager.instance
          .restoreFromValidationResult(result);
      if (!mounted) return;
      await reloadAllAppBlocs(context);
      await _proceedToApp();
    } on BackupException catch (e) {
      if (mounted) alertBoxMessage(context, e.message);
    } catch (e) {
      if (mounted) alertBoxMessage(context, 'Restore failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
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
        child: ResponsiveBody(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 24),
                  child: FintechCard(
                    gradient: colors.heroGradient,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.restore_rounded,
                            color: colors.accent,
                            size: 34,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Welcome Back!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Would you like to restore your previous Thaalam Life Tracker data?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        CustomButton(
                          title: 'Restore from Phone Storage',
                          width: double.infinity,
                          ontap: _busy ? () {} : _restoreFromPhone,
                        ),
                        const SizedBox(height: 14),
                        TextButton(
                          onPressed: _busy ? null : _proceedToApp,
                          child: Text(
                            'Start Fresh',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
      ),
    );
  }
}
