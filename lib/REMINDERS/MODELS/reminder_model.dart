class ReminderSoundOption {
  final String resourceName;
  final String label;

  const ReminderSoundOption({
    required this.resourceName,
    required this.label,
  });
}

const List<ReminderSoundOption> kReminderSounds = [
  ReminderSoundOption(
    resourceName: 'reminder_bell',
    label: 'Reminder Bell (Default)',
  ),
  ReminderSoundOption(
    resourceName: 'reminder_chime',
    label: 'Soft Chime',
  ),
];

class ReminderModel {
  final int id;
  final String title;
  final String description;
  final String scheduledAt;
  final bool isCompleted;
  final String soundName;
  final String createdAt;
  final String updatedAt;

  const ReminderModel({
    required this.id,
    required this.title,
    required this.description,
    required this.scheduledAt,
    required this.isCompleted,
    this.soundName = 'reminder_bell',
    required this.createdAt,
    required this.updatedAt,
  });

  DateTime get scheduledDateTime =>
      DateTime.tryParse(scheduledAt) ?? DateTime.now();

  bool isOverdue(DateTime now) =>
      !isCompleted && scheduledDateTime.isBefore(now);

  bool isToday(DateTime now) {
    final dt = scheduledDateTime;
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  bool isUpcoming(DateTime now) =>
      !isCompleted && scheduledDateTime.isAfter(now);

  ReminderModel copyWith({
    int? id,
    String? title,
    String? description,
    String? scheduledAt,
    bool? isCompleted,
    String? soundName,
    String? createdAt,
    String? updatedAt,
  }) {
    return ReminderModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isCompleted: isCompleted ?? this.isCompleted,
      soundName: soundName ?? this.soundName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ReminderModel.fromMap(Map<String, dynamic> map) {
    return ReminderModel(
      id: (map['REMINDER_ID'] as num).toInt(),
      title: (map['TITLE'] ?? '').toString(),
      description: (map['DESCRIPTION'] ?? '').toString(),
      scheduledAt: (map['SCHEDULED_AT'] ?? '').toString(),
      isCompleted: ((map['IS_COMPLETED'] as num?)?.toInt() ?? 0) == 1,
      soundName: (map['SOUND_NAME'] ?? 'reminder_bell').toString(),
      createdAt: (map['CREATED_AT'] ?? '').toString(),
      updatedAt: (map['UPDATED_AT'] ?? '').toString(),
    );
  }
}
