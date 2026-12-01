enum NotificationModule {
  expense,
  workout,
  diary,
  notes,
}

class ReminderSlot {
  final int index;
  final int hour;
  final int minute;
  final String label;
  final String formattedTime;

  const ReminderSlot({
    required this.index,
    required this.hour,
    required this.minute,
    required this.label,
    required this.formattedTime,
  });
}

const List<ReminderSlot> kDailyReminderSlots = [
  ReminderSlot(
    index: 0,
    hour: 9,
    minute: 0,
    label: 'Morning',
    formattedTime: '9:00 AM',
  ),
  ReminderSlot(
    index: 1,
    hour: 12,
    minute: 0,
    label: 'Noon',
    formattedTime: '12:00 PM',
  ),
  ReminderSlot(
    index: 2,
    hour: 15,
    minute: 0,
    label: 'Afternoon',
    formattedTime: '3:00 PM',
  ),
  ReminderSlot(
    index: 3,
    hour: 18,
    minute: 0,
    label: 'Evening',
    formattedTime: '6:00 PM',
  ),
  ReminderSlot(
    index: 4,
    hour: 21,
    minute: 0,
    label: 'Night',
    formattedTime: '9:00 PM',
  ),
];

class NotificationPreferences {
  final bool masterEnabled;
  final bool expenseEnabled;
  final bool workoutEnabled;
  final bool diaryEnabled;
  final bool notesEnabled;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final String personalReminderSound;

  const NotificationPreferences({
    this.masterEnabled = true,
    this.expenseEnabled = true,
    this.workoutEnabled = true,
    this.diaryEnabled = true,
    this.notesEnabled = true,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.personalReminderSound = 'reminder_bell',
  });

  bool isModuleEnabled(NotificationModule module) {
    if (!masterEnabled) return false;
    switch (module) {
      case NotificationModule.expense:
        return expenseEnabled;
      case NotificationModule.workout:
        return workoutEnabled;
      case NotificationModule.diary:
        return diaryEnabled;
      case NotificationModule.notes:
        return notesEnabled;
    }
  }

  NotificationPreferences copyWith({
    bool? masterEnabled,
    bool? expenseEnabled,
    bool? workoutEnabled,
    bool? diaryEnabled,
    bool? notesEnabled,
    bool? soundEnabled,
    bool? vibrationEnabled,
    String? personalReminderSound,
  }) {
    return NotificationPreferences(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      expenseEnabled: expenseEnabled ?? this.expenseEnabled,
      workoutEnabled: workoutEnabled ?? this.workoutEnabled,
      diaryEnabled: diaryEnabled ?? this.diaryEnabled,
      notesEnabled: notesEnabled ?? this.notesEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      personalReminderSound:
          personalReminderSound ?? this.personalReminderSound,
    );
  }
}

class NotificationPermissionStatus {
  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;

  const NotificationPermissionStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
  });
}

class NotificationCompletionStatus {
  final bool expenseCompleted;
  final bool workoutCompleted;
  final bool diaryCompleted;
  final bool notesCompleted;

  const NotificationCompletionStatus({
    required this.expenseCompleted,
    required this.workoutCompleted,
    required this.diaryCompleted,
    required this.notesCompleted,
  });

  bool isCompleted(NotificationModule module) {
    switch (module) {
      case NotificationModule.expense:
        return expenseCompleted;
      case NotificationModule.workout:
        return workoutCompleted;
      case NotificationModule.diary:
        return diaryCompleted;
      case NotificationModule.notes:
        return notesCompleted;
    }
  }

  bool get allCompleted =>
      expenseCompleted && workoutCompleted && diaryCompleted && notesCompleted;
}
