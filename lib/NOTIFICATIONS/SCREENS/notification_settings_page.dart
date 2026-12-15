import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage>
    with WidgetsBindingObserver {
  NotificationPreferences _prefs = const NotificationPreferences();
  NotificationPermissionStatus _permStatus = const NotificationPermissionStatus(
    notificationsEnabled: true,
    exactAlarmsEnabled: true,
  );
  int _pendingCount = 0;
  bool _loading = true;
  String? _previewingSound;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    NotificationService.instance.stopReminderSoundPreview();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatusAndSync();
    }
  }

  Future<void> _load() async {
    final loaded = await NotificationService.instance.loadPreferences();
    final perm = await NotificationService.instance.checkPermissionStatus();
    final count =
        await NotificationService.instance.getPendingNotificationCount();
    if (!mounted) return;
    setState(() {
      _prefs = loaded;
      _permStatus = perm;
      _pendingCount = count;
      _loading = false;
    });
  }

  Future<void> _refreshStatusAndSync() async {
    if (!mounted) return;
    await NotificationService.instance.syncAllReminders(
      expenseRepo: context.read<ExpenseRepository>(),
      workoutRepo: context.read<WorkoutRepository>(),
      diaryRepo: context.read<DiaryRepository>(),
      noteRepo: context.read<NoteRepository>(),
    );
    final perm = await NotificationService.instance.checkPermissionStatus();
    final count =
        await NotificationService.instance.getPendingNotificationCount();
    if (!mounted) return;
    setState(() {
      _permStatus = perm;
      _pendingCount = count;
    });
  }

  Future<void> _updatePreferences(
    NotificationPreferences updated, {
    bool requestPermissionIfEnabling = false,
  }) async {
    setState(() => _prefs = updated);
    await NotificationService.instance.savePreferences(updated);

    if (requestPermissionIfEnabling && updated.masterEnabled) {
      await NotificationService.instance.requestPermissions();
    }

    await _refreshStatusAndSync();
  }

  Future<void> _previewPersonalSound(String soundName) async {
    setState(() => _previewingSound = soundName);
    await NotificationService.instance.previewReminderSound(soundName);
  }

  Future<void> _selectPersonalSound(String soundName) async {
    await _previewPersonalSound(soundName);
    final updated = _prefs.copyWith(personalReminderSound: soundName);
    setState(() => _prefs = updated);
    await NotificationService.instance.savePreferences(updated);
    try {
      final reminders = await context.read<ReminderRepository>().fetchReminders();
      await NotificationService.instance.syncPersonalReminders(reminders);
    } catch (_) {}
  }

  Future<void> _sendTest(NotificationModule module, String label) async {
    final status = await NotificationService.instance.checkPermissionStatus();
    if (!status.notificationsEnabled) {
      await NotificationService.instance.requestPermissions();
    }
    await NotificationService.instance.showTestNotification(module);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label test notification sent'),
        duration: const Duration(seconds: 2),
      ),
    );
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
          "Notifications & Reminders",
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
                    if (!_permStatus.notificationsEnabled) ...[
                      _PermissionWarningCard(
                        icon: Icons.notifications_off_rounded,
                        color: colors.danger,
                        title: "Notifications Disabled",
                        description:
                            "Notification permission is denied on this device. Reminders cannot appear until notifications are allowed.",
                        actionLabel: "Allow Notifications",
                        onPressed: () async {
                          await NotificationService.instance
                              .requestPermissions();
                          await _refreshStatusAndSync();
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!_permStatus.exactAlarmsEnabled) ...[
                      _PermissionWarningCard(
                        icon: Icons.alarm_off_rounded,
                        color: colors.warning,
                        title: "Exact Alarms Restricted",
                        description:
                            "Android is currently using inexact alarms, which can delay reminders during Doze mode. Allow Alarms & Reminders for exact 9 AM – 9 PM delivery.",
                        actionLabel: "Allow Exact Alarms",
                        onPressed: () async {
                          await NotificationService.instance
                              .requestExactAlarmPermission();
                          await _refreshStatusAndSync();
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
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
                              _prefs.masterEnabled
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_off_rounded,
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
                                  "Daily Smart Reminders",
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  "$_pendingCount upcoming scheduled • Stops once completed",
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: _prefs.masterEnabled,
                            activeTrackColor: colors.accent,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(masterEnabled: val),
                              requestPermissionIfEnabling: val,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Tracker Reminders",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FintechCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          _ModuleSwitchTile(
                            icon: Icons.account_balance_wallet_rounded,
                            color: colors.accent,
                            title: "Expense Tracker",
                            subtitle:
                                "Cash chime • Remind if no expense logged today",
                            value: _prefs.expenseEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(expenseEnabled: val),
                            ),
                          ),
                          Divider(color: colors.border, height: 1),
                          _ModuleSwitchTile(
                            icon: Icons.fitness_center_rounded,
                            color: colors.accentCyan,
                            title: "Workout Tracker",
                            subtitle:
                                "Fitness chime • Remind until workout completed",
                            value: _prefs.workoutEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(workoutEnabled: val),
                            ),
                          ),
                          Divider(color: colors.border, height: 1),
                          _ModuleSwitchTile(
                            icon: Icons.book_rounded,
                            color: colors.accentSecondary,
                            title: "Personal Diary",
                            subtitle:
                                "Soft bell • Private reminder until entry saved",
                            value: _prefs.diaryEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(diaryEnabled: val),
                            ),
                          ),
                          Divider(color: colors.border, height: 1),
                          _ModuleSwitchTile(
                            icon: Icons.sticky_note_2_rounded,
                            color: colors.warning,
                            title: "Quick Notes",
                            subtitle:
                                "Short ping • Remind if no note updated today",
                            value: _prefs.notesEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(notesEnabled: val),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Alert Behavior",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FintechCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          _ModuleSwitchTile(
                            icon: Icons.volume_up_rounded,
                            color: colors.accent,
                            title: "Notification Sound",
                            subtitle:
                                "Distinct custom tone for each tracker channel",
                            value: _prefs.soundEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(soundEnabled: val),
                            ),
                          ),
                          Divider(color: colors.border, height: 1),
                          _ModuleSwitchTile(
                            icon: Icons.vibration_rounded,
                            color: colors.accentCyan,
                            title: "Vibration",
                            subtitle: "Vibrate when a reminder arrives",
                            value: _prefs.vibrationEnabled,
                            enabled: _prefs.masterEnabled,
                            onChanged: (val) => _updatePreferences(
                              _prefs.copyWith(vibrationEnabled: val),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Personal Reminder Sound",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FintechCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < kReminderSounds.length; i++) ...[
                            if (i > 0) Divider(color: colors.border, height: 1),
                            _PersonalSoundOptionTile(
                              label: kReminderSounds[i].label,
                              subtitle: i == 0
                                  ? "Classic clear alert bell"
                                  : "Gentle melodic chime",
                              selected: _prefs.personalReminderSound ==
                                  kReminderSounds[i].resourceName,
                              isPreviewing: _previewingSound ==
                                  kReminderSounds[i].resourceName,
                              onSelect: () => _selectPersonalSound(
                                kReminderSounds[i].resourceName,
                              ),
                              onPreview: () => _previewPersonalSound(
                                kReminderSounds[i].resourceName,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Daily Schedule",
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          "4 hourly slots in local time",
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FintechCard(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: kDailyReminderSlots.map((slot) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                  color: colors.accent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "${slot.label} • ${slot.formattedTime}",
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Test Feature Notifications",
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
                            "Send an immediate alert to verify each channel's sound, vibration, and notification shade display.",
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _TestNotifButton(
                                label: "Test Expense",
                                icon: Icons.account_balance_wallet_rounded,
                                color: colors.accent,
                                onTap: () => _sendTest(
                                  NotificationModule.expense,
                                  "Expense",
                                ),
                              ),
                              _TestNotifButton(
                                label: "Test Workout",
                                icon: Icons.fitness_center_rounded,
                                color: colors.accentCyan,
                                onTap: () => _sendTest(
                                  NotificationModule.workout,
                                  "Workout",
                                ),
                              ),
                              _TestNotifButton(
                                label: "Test Diary",
                                icon: Icons.book_rounded,
                                color: colors.accentSecondary,
                                onTap: () => _sendTest(
                                  NotificationModule.diary,
                                  "Diary",
                                ),
                              ),
                              _TestNotifButton(
                                label: "Test Notes",
                                icon: Icons.sticky_note_2_rounded,
                                color: colors.warning,
                                onTap: () => _sendTest(
                                  NotificationModule.notes,
                                  "Notes",
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Device & Battery Troubleshooting",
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
                          _TroubleshootRow(
                            title: "Battery & Background Optimization",
                            body:
                                "On Samsung, OnePlus, Oppo, Vivo, Xiaomi/Redmi, and Realme devices, set Thaalam Life Tracker's Battery usage to 'Unrestricted' / 'Allow background activity' so the OS does not freeze scheduled alarms.",
                          ),
                          const SizedBox(height: 10),
                          _TroubleshootRow(
                            title: "Alarms & Reminders (Android 12+)",
                            body:
                                "Enable 'Alarms & reminders' in App Info so 9 AM – 12 PM hourly alerts fire on time instead of being batched by Doze mode.",
                          ),
                          const SizedBox(height: 10),
                          _TroubleshootRow(
                            title: "Force Stop Limitation",
                            body:
                                "If you manually 'Force Stop' Thaalam Life Tracker from Android Settings, Android cancels all pending alarms until you open the app again.",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PermissionWarningCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onPressed;

  const _PermissionWarningCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return FintechCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onPressed,
              child: Text(
                actionLabel,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestNotifButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _TestNotifButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.32)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TroubleshootRow extends StatelessWidget {
  final String title;
  final String body;

  const _TroubleshootRow({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          body,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _ModuleSwitchTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ModuleSwitchTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeTrackColor: colors.accent,
              onChanged: enabled ? onChanged : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalSoundOptionTile extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final bool isPreviewing;
  final VoidCallback onSelect;
  final VoidCallback onPreview;

  const _PersonalSoundOptionTile({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.isPreviewing,
    required this.onSelect,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (selected ? colors.accent : colors.textSecondary)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? colors.accent : colors.textSecondary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Play $label',
              onPressed: onPreview,
              style: IconButton.styleFrom(
                backgroundColor: colors.accent.withValues(alpha: 0.12),
                foregroundColor: colors.accent,
              ),
              icon: Icon(
                isPreviewing
                    ? Icons.volume_up_rounded
                    : Icons.play_arrow_rounded,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
