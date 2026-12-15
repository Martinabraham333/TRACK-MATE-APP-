import 'package:intl/intl.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';

class ScheduledReminderPlan {
  final int id;
  final NotificationModule module;
  final ReminderSlot slot;
  final DateTime scheduledLocal;
  final String title;
  final String body;
  final String payload;

  const ScheduledReminderPlan({
    required this.id,
    required this.module,
    required this.slot,
    required this.scheduledLocal,
    required this.title,
    required this.body,
    required this.payload,
  });
}

/// Pure scheduling and completion logic for Track Mate's hourly-staggered
/// daily module reminders.
class NotificationPlanner {
  static const int scheduleHorizonDays = 2;

  static const Map<NotificationModule, String> _modulePrompts = {
    NotificationModule.expense: "Have you recorded today's expenses?",
    NotificationModule.workout: 'Ready to complete your daily workout?',
    NotificationModule.diary: 'Take a moment to write about your day.',
    NotificationModule.notes: 'Anything important to note today?',
  };

  static ReminderSlot slotForModule(NotificationModule module) =>
      kDailyReminderSlots[module.index];

  static String greetingPrefix({
    required int hour,
    String nickname = '',
  }) {
    final period = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final cleanName = nickname.trim();
    if (cleanName.isEmpty) {
      return '$period!';
    }
    return '$period, $cleanName!';
  }

  static String promptForModule(NotificationModule module) =>
      _modulePrompts[module]!;

  static String personalizedMessage({
    required NotificationModule module,
    required int hour,
    String nickname = '',
  }) {
    final greeting = greetingPrefix(hour: hour, nickname: nickname);
    final prompt = promptForModule(module);
    return '$greeting $prompt';
  }

  static String titleForModule(NotificationModule module) {
    switch (module) {
      case NotificationModule.expense:
        return 'Expense Tracker';
      case NotificationModule.workout:
        return 'Workout Tracker';
      case NotificationModule.diary:
        return 'Personal Diary';
      case NotificationModule.notes:
        return 'Quick Notes';
    }
  }

  static String channelIdForModule(
    NotificationModule module, {
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) {
    final suffix = '${soundEnabled ? 's' : 'm'}${vibrationEnabled ? 'v' : 'n'}';
    switch (module) {
      case NotificationModule.expense:
        return 'track_mate_expense_v2_$suffix';
      case NotificationModule.workout:
        return 'track_mate_workout_v2_$suffix';
      case NotificationModule.diary:
        return 'track_mate_diary_v2_$suffix';
      case NotificationModule.notes:
        return 'track_mate_notes_v2_$suffix';
    }
  }

  static String rawSoundNameForModule(NotificationModule module) {
    switch (module) {
      case NotificationModule.expense:
        return 'expense_chime';
      case NotificationModule.workout:
        return 'workout_pulse';
      case NotificationModule.diary:
        return 'diary_soft';
      case NotificationModule.notes:
        return 'notes_ping';
    }
  }

  static List<String> legacyChannelIds() => const [
        'track_mate_expense',
        'track_mate_workout',
        'track_mate_diary',
        'track_mate_notes',
      ];

  /// Unique notification ID for personal reminders (strictly >= 10001, never
  /// colliding with daily tracker slots 100..414 or test IDs 901..904).
  static int personalReminderNotificationId(int reminderId) =>
      10000 + (reminderId.abs() % 1000000);

  /// Unique notification ID for the 10-minute pre-alert of a personal reminder.
  static int personalReminderPreNotificationId(int reminderId) =>
      2000000 + (reminderId.abs() % 1000000);

  static const Duration personalReminderLeadTime = Duration(minutes: 10);

  /// Returns the local DateTime 10 minutes before [scheduledAt] when that
  /// lead time is still in the future, or [scheduledAt] itself if the reminder
  /// is less than 10 minutes away (and still in the future). Returns `null` if
  /// [isCompleted] is true or [scheduledAt] is not after [now].
  static DateTime? personalReminderNotifyAt({
    required DateTime scheduledAt,
    required DateTime now,
    bool isCompleted = false,
  }) {
    if (isCompleted) return null;
    if (!scheduledAt.isAfter(now)) return null;
    final notifyAt = scheduledAt.subtract(personalReminderLeadTime);
    if (notifyAt.isAfter(now)) {
      return notifyAt;
    }
    return scheduledAt;
  }

  static String personalReminderChannelId(
    String soundName, {
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) {
    final safeSound =
        soundName.isEmpty ? 'reminder_bell' : soundName.trim();
    final suffix = '${soundEnabled ? 's' : 'm'}${vibrationEnabled ? 'v' : 'n'}';
    return 'track_mate_personal_reminder_v2_${safeSound}_$suffix';
  }

  /// Deterministic unique notification ID in [100..414].
  /// Uses a 2-day parity bit so today's and tomorrow's IDs never collide,
  /// allowing today's reminders to be cancelled without touching tomorrow's.
  static int notificationId(
    NotificationModule module,
    DateTime localDate,
    int slotIndex,
  ) {
    final dayOnly = DateTime(localDate.year, localDate.month, localDate.day);
    final parity = dayOnly.difference(DateTime(2026, 1, 1)).inDays.abs() % 2;
    return (module.index + 1) * 100 + parity * 10 + slotIndex;
  }

  static List<int> idsForDate(NotificationModule module, DateTime localDate) {
    // Include legacy slot indices 0..4 so any previously scheduled simultaneous
    // alarms are cleanly cancelled when upgrading or rescheduling.
    return [
      for (int slotIndex = 0; slotIndex < 5; slotIndex++)
        notificationId(module, localDate, slotIndex),
    ];
  }

  static List<int> allIds() {
    final ids = <int>[];
    final today = DateTime(2026, 1, 1);
    final tomorrow = DateTime(2026, 1, 2);
    for (final module in NotificationModule.values) {
      ids.addAll(idsForDate(module, today));
      ids.addAll(idsForDate(module, tomorrow));
    }
    return ids;
  }

  /// Builds the exact set of future notifications to schedule over a 2-day
  /// horizon (today's remaining slots + tomorrow's full day), distributing the
  /// 4 modules across separate 1-hour-spaced slots.
  ///
  /// - Never schedules past slots from earlier today (avoids missed-slot bursts).
  /// - Skips today's slot for any completed or disabled module.
  /// - Schedules tomorrow's slots for enabled modules so reminders resume on
  ///   the next local calendar day even if the app stays closed.
  static List<ScheduledReminderPlan> buildSchedulePlan({
    required DateTime now,
    required NotificationPreferences prefs,
    required NotificationCompletionStatus completion,
    String nickname = '',
  }) {
    final plan = <ScheduledReminderPlan>[];
    final baseDate = DateTime(now.year, now.month, now.day);

    for (var dayOffset = 0; dayOffset < scheduleHorizonDays; dayOffset++) {
      final targetDate = baseDate.add(Duration(days: dayOffset));

      for (final module in NotificationModule.values) {
        if (!prefs.isModuleEnabled(module)) continue;
        if (dayOffset == 0 && completion.isCompleted(module)) continue;

        final slot = slotForModule(module);
        final scheduled = DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
          slot.hour,
          slot.minute,
        );
        if (!scheduled.isAfter(now)) continue;

        plan.add(
          ScheduledReminderPlan(
            id: notificationId(module, targetDate, slot.index),
            module: module,
            slot: slot,
            scheduledLocal: scheduled,
            title: titleForModule(module),
            body: personalizedMessage(
              module: module,
              hour: slot.hour,
              nickname: nickname,
            ),
            payload: module.name,
          ),
        );
      }
    }

    return plan;
  }

  static bool isExpenseCompletedForDate(
    List<ExpenseModel> expenses,
    DateTime date,
  ) {
    final targetKey = DateFormat('MMM dd yyyy').format(date);
    return expenses.any((e) => e.val3.toString().trim() == targetKey);
  }

  static bool isWorkoutCompletedForDate(
    List<WorkoutModel> workouts,
    List<WorkoutLogModel> logs,
    DateTime date,
  ) {
    final targetKey = WorkoutAnalytics.formatKey(date);
    if (workouts.isEmpty) {
      return logs.any((l) => l.date == targetKey);
    }
    final analytics = WorkoutAnalytics.compute(
      workouts: workouts,
      logs: logs,
      referenceDate: date,
    );
    return analytics.dayStatusMap[targetKey] == DayWorkoutStatus.completed;
  }

  static bool isNoteCompletedForDate(List<NoteModel> notes, DateTime date) {
    for (final note in notes) {
      final created = DateTime.tryParse(note.createdAt)?.toLocal();
      final updated = DateTime.tryParse(note.updatedAt)?.toLocal();
      if (created != null && _isSameCalendarDay(created, date)) return true;
      if (updated != null && _isSameCalendarDay(updated, date)) return true;
    }
    return false;
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
