import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';

class WorkoutRepository {
  Future<int> addWorkout({
    required String name,
    required String description,
    required String type,
    int? targetDuration,
  }) async {
    final id = await db.insert('WORKOUT', {
      'NAME': name.trim(),
      'DESCRIPTION': description.trim(),
      'TYPE': type.trim(),
      'TARGET_DURATION': targetDuration,
      'CREATED_AT': DateTime.now().toIso8601String(),
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<List<WorkoutModel>> fetchWorkouts() async {
    final rows = await db.query('WORKOUT', orderBy: 'WORKOUT_ID DESC');
    return rows.map((row) => WorkoutModel.fromMap(row)).toList();
  }

  Future<void> updateWorkout({
    required int id,
    required String name,
    required String description,
    required String type,
    int? targetDuration,
  }) async {
    await db.update(
      'WORKOUT',
      {
        'NAME': name.trim(),
        'DESCRIPTION': description.trim(),
        'TYPE': type.trim(),
        'TARGET_DURATION': targetDuration,
      },
      where: 'WORKOUT_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteWorkout(int id) async {
    await db.delete('WORKOUT', where: 'WORKOUT_ID = ?', whereArgs: [id]);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<int> logWorkoutSession({
    required int workoutId,
    required String date,
    required int durationMinutes,
    required int sessionsCount,
    String notes = '',
  }) async {
    final id = await db.insert('WORKOUT_LOG', {
      'WORKOUT_ID': workoutId,
      'DATE': date,
      'COMPLETED_AT': DateTime.now().toIso8601String(),
      'DURATION_MINUTES': durationMinutes,
      'SESSIONS_COUNT': sessionsCount,
      'NOTES': notes.trim(),
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<void> updateWorkoutLog({
    required int logId,
    required int durationMinutes,
    required int sessionsCount,
    String notes = '',
  }) async {
    await db.update(
      'WORKOUT_LOG',
      {
        'DURATION_MINUTES': durationMinutes,
        'SESSIONS_COUNT': sessionsCount,
        'NOTES': notes.trim(),
      },
      where: 'LOG_ID = ?',
      whereArgs: [logId],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteWorkoutLog(int logId) async {
    await db.delete('WORKOUT_LOG', where: 'LOG_ID = ?', whereArgs: [logId]);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<List<WorkoutLogModel>> fetchAllLogs() async {
    final rows = await db.rawQuery('''
      SELECT l.*, w.NAME, w.TYPE
      FROM WORKOUT_LOG l
      INNER JOIN WORKOUT w ON l.WORKOUT_ID = w.WORKOUT_ID
      ORDER BY l.DATE DESC, l.COMPLETED_AT DESC
    ''');
    return rows.map((row) => WorkoutLogModel.fromMap(row)).toList();
  }
}
