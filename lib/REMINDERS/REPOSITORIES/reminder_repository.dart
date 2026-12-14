import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';

class ReminderRepository {
  Future<int> addReminder({
    required String title,
    required String description,
    required DateTime scheduledAt,
    String soundName = 'reminder_bell',
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final id = await db.insert('REMINDER', {
      'TITLE': title.trim(),
      'DESCRIPTION': description.trim(),
      'SCHEDULED_AT': scheduledAt.toIso8601String(),
      'IS_COMPLETED': 0,
      'SOUND_NAME': soundName,
      'CREATED_AT': nowIso,
      'UPDATED_AT': nowIso,
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<List<ReminderModel>> fetchReminders() async {
    final rows = await db.query(
      'REMINDER',
      orderBy: 'CREATED_AT DESC, REMINDER_ID DESC',
    );
    return rows.map(ReminderModel.fromMap).toList();
  }

  Future<ReminderModel?> fetchReminderById(int id) async {
    final rows = await db.query(
      'REMINDER',
      where: 'REMINDER_ID = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ReminderModel.fromMap(rows.first);
  }

  Future<void> updateReminder({
    required int id,
    required String title,
    required String description,
    required DateTime scheduledAt,
    required bool isCompleted,
    String soundName = 'reminder_bell',
  }) async {
    await db.update(
      'REMINDER',
      {
        'TITLE': title.trim(),
        'DESCRIPTION': description.trim(),
        'SCHEDULED_AT': scheduledAt.toIso8601String(),
        'IS_COMPLETED': isCompleted ? 1 : 0,
        'SOUND_NAME': soundName,
        'UPDATED_AT': DateTime.now().toIso8601String(),
      },
      where: 'REMINDER_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> setCompleted({
    required int id,
    required bool isCompleted,
  }) async {
    await db.update(
      'REMINDER',
      {
        'IS_COMPLETED': isCompleted ? 1 : 0,
        'UPDATED_AT': DateTime.now().toIso8601String(),
      },
      where: 'REMINDER_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteReminder(int id) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        'REMINDER',
        where: 'REMINDER_ID = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final row = rows.first;
        final scheduled = (row['SCHEDULED_AT'] ?? '').toString();
        await RecycleBinRepository.archiveRecord(
          executor: txn,
          type: RecycleBinItemType.reminder,
          originalId: id,
          title: (row['TITLE'] ?? 'Reminder').toString(),
          subtitle: scheduled.isNotEmpty ? 'Scheduled: $scheduled' : 'Reminder',
          payload: Map<String, dynamic>.from(row),
        );
      }
      await txn.delete('REMINDER', where: 'REMINDER_ID = ?', whereArgs: [id]);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
