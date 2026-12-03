import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';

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

  // ---------------------------------------------------------------------------
  // Simple Offline Workout Tracker (exercises, workouts, workout_details)
  // ---------------------------------------------------------------------------

  Future<List<ExerciseItem>> fetchExercises() async {
    final rows = await db.query(
      'exercises',
      orderBy: 'category ASC, name COLLATE NOCASE ASC',
    );
    return rows.map(ExerciseItem.fromMap).toList();
  }

  Future<int> addExercise({
    required String name,
    required String category,
    bool isCustom = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Exercise name cannot be empty.');
    }
    final id = await db.insert('exercises', {
      'name': trimmed,
      'category': category.trim().isEmpty ? 'Other' : category.trim(),
      'is_custom': isCustom ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<void> updateExercise({
    required int id,
    required String name,
    required String category,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Exercise name cannot be empty.');
    }
    await db.update(
      'exercises',
      {
        'name': trimmed,
        'category': category.trim().isEmpty ? 'Other' : category.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteExercise(int id) async {
    final refs = await db.rawQuery(
      'SELECT COUNT(*) AS C FROM workout_details WHERE exercise_id = ?',
      [id],
    );
    final refCount = (refs.first['C'] as num?)?.toInt() ?? 0;
    if (refCount > 0) {
      throw StateError(
        'This exercise is used in $refCount workout record(s) and cannot be deleted.',
      );
    }
    await db.delete('exercises', where: 'id = ?', whereArgs: [id]);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<int> _getOrCreateWorkoutIdTx(
    Transaction txn,
    String workoutDate,
  ) async {
    final existing = await txn.query(
      'workouts',
      where: 'workout_date = ?',
      whereArgs: [workoutDate],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return (existing.first['id'] as num).toInt();
    }
    final nowIso = DateTime.now().toIso8601String();
    return await txn.insert('workouts', {
      'workout_date': workoutDate,
      'notes': '',
      'status': DailyWorkoutStatus.unfinished.dbValue,
      'created_at': nowIso,
      'updated_at': nowIso,
    });
  }

  Future<void> _recomputeWorkoutStatusTx(
    Transaction txn,
    int workoutId,
  ) async {
    final rows = await txn.query(
      'workout_details',
      columns: ['is_completed', 'is_skipped'],
      where: 'workout_id = ?',
      whereArgs: [workoutId],
    );
    String nextStatus = DailyWorkoutStatus.unfinished.dbValue;
    if (rows.isNotEmpty) {
      int completed = 0;
      int skipped = 0;
      for (final r in rows) {
        if (((r['is_completed'] as num?)?.toInt() ?? 0) == 1) completed++;
        if (((r['is_skipped'] as num?)?.toInt() ?? 0) == 1) skipped++;
      }
      if (completed > 0 && (completed + skipped) == rows.length) {
        nextStatus = DailyWorkoutStatus.completed.dbValue;
      } else if (completed > 0 || skipped > 0) {
        nextStatus = DailyWorkoutStatus.partial.dbValue;
      }
    }
    await txn.update(
      'workouts',
      {
        'status': nextStatus,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [workoutId],
    );
  }

  Future<List<DailyWorkout>> fetchAllDailyWorkouts() async {
    final workoutRows = await db.query(
      'workouts',
      orderBy: 'workout_date DESC, id DESC',
    );
    if (workoutRows.isEmpty) return [];

    final detailRows = await db.rawQuery('''
      SELECT d.*, e.name AS exercise_name, e.category AS exercise_category
      FROM workout_details d
      INNER JOIN exercises e ON d.exercise_id = e.id
      ORDER BY d.id ASC
    ''');

    final Map<int, List<WorkoutDetailItem>> detailsByWorkout = {};
    for (final row in detailRows) {
      final item = WorkoutDetailItem.fromMap(row);
      detailsByWorkout.putIfAbsent(item.workoutId, () => []).add(item);
    }

    return workoutRows.map((row) {
      final id = (row['id'] as num).toInt();
      return DailyWorkout.fromMap(
        row,
        details: detailsByWorkout[id] ?? const [],
      );
    }).toList();
  }

  Future<void> addExerciseToDate({
    required String workoutDate,
    int? exerciseId,
    String? exerciseName,
    String exerciseCategory = 'Other',
    bool isCustomExercise = false,
    ExerciseMeasurementType measurementType = ExerciseMeasurementType.reps,
    required double targetValue,
    int sets = 3,
    int reps = 10,
    double weight = 0.0,
  }) async {
    await db.transaction((txn) async {
      int resolvedExerciseId;
      if (exerciseId != null) {
        resolvedExerciseId = exerciseId;
      } else {
        final trimmed = (exerciseName ?? '').trim();
        if (trimmed.isEmpty) {
          throw ArgumentError('Exercise name cannot be empty.');
        }
        final existing = await txn.query(
          'exercises',
          where: 'LOWER(name) = ?',
          whereArgs: [trimmed.toLowerCase()],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          resolvedExerciseId = (existing.first['id'] as num).toInt();
        } else {
          resolvedExerciseId = await txn.insert('exercises', {
            'name': trimmed,
            'category': exerciseCategory,
            'is_custom': isCustomExercise ? 1 : 0,
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }

      final workoutId = await _getOrCreateWorkoutIdTx(txn, workoutDate);
      final safeTarget = measurementType == ExerciseMeasurementType.setsReps
          ? (sets < 1 ? 1 : sets).toDouble()
          : (targetValue <= 0 ? 1.0 : targetValue);

      await txn.insert('workout_details', {
        'workout_id': workoutId,
        'exercise_id': resolvedExerciseId,
        'sets': sets < 1 ? 1 : sets,
        'reps': reps < 1 ? 1 : reps,
        'weight': weight < 0 ? 0.0 : weight,
        'measurement_type': measurementType.dbValue,
        'target_value': safeTarget,
        'completed_value': 0.0,
        'is_completed': 0,
        'is_skipped': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
      await _recomputeWorkoutStatusTx(txn, workoutId);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> updateWorkoutDetail({
    required int detailId,
    required int workoutId,
    required int sets,
    required int reps,
    required double weight,
    required ExerciseMeasurementType measurementType,
    required double targetValue,
    required double completedValue,
    required bool isCompleted,
    required bool isSkipped,
  }) async {
    final safeTarget = measurementType == ExerciseMeasurementType.setsReps
        ? (sets < 1 ? 1 : sets).toDouble()
        : (targetValue <= 0 ? 1.0 : targetValue);
    final safeCompleted = completedValue < 0 ? 0.0 : completedValue;
    final effectiveCompleted =
        !isSkipped && (isCompleted || safeCompleted >= safeTarget);

    await db.transaction((txn) async {
      await txn.update(
        'workout_details',
        {
          'sets': sets < 1 ? 1 : sets,
          'reps': reps < 1 ? 1 : reps,
          'weight': weight < 0 ? 0.0 : weight,
          'measurement_type': measurementType.dbValue,
          'target_value': safeTarget,
          'completed_value':
              effectiveCompleted && safeCompleted < safeTarget
                  ? safeTarget
                  : safeCompleted,
          'is_completed': effectiveCompleted ? 1 : 0,
          'is_skipped': isSkipped ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [detailId],
      );
      await _recomputeWorkoutStatusTx(txn, workoutId);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteWorkoutDetail({
    required int detailId,
    required int workoutId,
  }) async {
    await db.transaction((txn) async {
      await txn.delete(
        'workout_details',
        where: 'id = ?',
        whereArgs: [detailId],
      );
      await _recomputeWorkoutStatusTx(txn, workoutId);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> updateDailyWorkoutNotes({
    required String workoutDate,
    required String notes,
  }) async {
    await db.transaction((txn) async {
      final workoutId = await _getOrCreateWorkoutIdTx(txn, workoutDate);
      await txn.update(
        'workouts',
        {
          'notes': notes.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [workoutId],
      );
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> markDailyWorkoutCompleted(int workoutId) async {
    await db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE workout_details SET is_completed = 1, completed_value = target_value WHERE workout_id = ? AND is_skipped = 0',
        [workoutId],
      );
      await txn.update(
        'workouts',
        {
          'status': DailyWorkoutStatus.completed.dbValue,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [workoutId],
      );
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<int> copyWorkoutFromDate({
    required String sourceDate,
    required String targetDate,
  }) async {
    int copiedCount = 0;
    await db.transaction((txn) async {
      final sourceRows = await txn.query(
        'workouts',
        where: 'workout_date = ?',
        whereArgs: [sourceDate],
        limit: 1,
      );
      if (sourceRows.isEmpty) {
        throw StateError('No workout found for $sourceDate.');
      }
      final sourceId = (sourceRows.first['id'] as num).toInt();
      final sourceDetails = await txn.query(
        'workout_details',
        where: 'workout_id = ?',
        whereArgs: [sourceId],
        orderBy: 'id ASC',
      );
      if (sourceDetails.isEmpty) {
        throw StateError('The selected workout has no exercises to copy.');
      }

      final targetId = await _getOrCreateWorkoutIdTx(txn, targetDate);
      final nowIso = DateTime.now().toIso8601String();
      for (final d in sourceDetails) {
        await txn.insert('workout_details', {
          'workout_id': targetId,
          'exercise_id': d['exercise_id'],
          'sets': d['sets'],
          'reps': d['reps'],
          'weight': d['weight'],
          'measurement_type': d['measurement_type'] ?? 'sets_reps',
          'target_value': d['target_value'] ?? d['sets'] ?? 3,
          'completed_value': 0.0,
          'is_completed': 0,
          'is_skipped': 0,
          'created_at': nowIso,
        });
        copiedCount++;
      }
      await _recomputeWorkoutStatusTx(txn, targetId);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return copiedCount;
  }

  Future<void> deleteDailyWorkout(int workoutId) async {
    await db.delete('workouts', where: 'id = ?', whereArgs: [workoutId]);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
