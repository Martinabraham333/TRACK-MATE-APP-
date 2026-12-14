import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';

class ReminderRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<int> addReminder({
    required String title,
    required String description,
    required DateTime scheduledAt,
    String soundName = 'reminder_bell',
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final id = await _db.nextId('REMINDER');
    await _db.collection('REMINDER').doc(id.toString()).set({
      'REMINDER_ID': id,
      'TITLE': title.trim(),
      'DESCRIPTION': description.trim(),
      'SCHEDULED_AT': scheduledAt.toIso8601String(),
      'IS_COMPLETED': 0,
      'SOUND_NAME': soundName,
      'CREATED_AT': nowIso,
      'UPDATED_AT': nowIso,
    });
    return id;
  }

  Future<List<ReminderModel>> fetchReminders() async {
    final snap = await _db
        .collection('REMINDER')
        .orderBy('CREATED_AT', descending: true)
        .get();
    final list =
        snap.docs.map((doc) => ReminderModel.fromMap(doc.data())).toList();
    list.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });
    return list;
  }

  Future<ReminderModel?> fetchReminderById(int id) async {
    final doc = await _db.collection('REMINDER').doc(id.toString()).get();
    if (!doc.exists || doc.data() == null) return null;
    return ReminderModel.fromMap(doc.data()!);
  }

  Future<void> updateReminder({
    required int id,
    required String title,
    required String description,
    required DateTime scheduledAt,
    required bool isCompleted,
    String soundName = 'reminder_bell',
  }) async {
    await _db.collection('REMINDER').doc(id.toString()).update({
      'TITLE': title.trim(),
      'DESCRIPTION': description.trim(),
      'SCHEDULED_AT': scheduledAt.toIso8601String(),
      'IS_COMPLETED': isCompleted ? 1 : 0,
      'SOUND_NAME': soundName,
      'UPDATED_AT': DateTime.now().toIso8601String(),
    });
  }

  Future<void> setCompleted({
    required int id,
    required bool isCompleted,
  }) async {
    await _db.collection('REMINDER').doc(id.toString()).update({
      'IS_COMPLETED': isCompleted ? 1 : 0,
      'UPDATED_AT': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteReminder(int id) async {
    final docRef = _db.collection('REMINDER').doc(id.toString());
    final snap = await docRef.get();
    if (snap.exists && snap.data() != null) {
      final row = Map<String, dynamic>.from(snap.data()!);
      final scheduled = (row['SCHEDULED_AT'] ?? '').toString();
      await RecycleBinRepository.archiveRecord(
        type: RecycleBinItemType.reminder,
        originalId: id,
        title: (row['TITLE'] ?? 'Reminder').toString(),
        subtitle: scheduled.isNotEmpty ? 'Scheduled: $scheduled' : 'Reminder',
        payload: row,
      );
      await docRef.delete();
    }
  }
}
