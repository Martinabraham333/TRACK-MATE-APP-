import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_rewards_models.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';

class WorkoutRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<int> addWorkout({
    required String name,
    required String description,
    required String type,
    int? targetDuration,
  }) async {
    final id = await _db.nextId('WORKOUT');
    await _db.collection('WORKOUT').doc(id.toString()).set({
      'WORKOUT_ID': id,
      'NAME': name.trim(),
      'DESCRIPTION': description.trim(),
      'TYPE': type.trim(),
      'TARGET_DURATION': targetDuration,
      'CREATED_AT': DateTime.now().toIso8601String(),
    });
    return id;
  }

  Future<List<WorkoutModel>> fetchWorkouts() async {
    final snap = await _db
        .collection('WORKOUT')
        .orderBy('WORKOUT_ID', descending: true)
        .get();
    return snap.docs.map((doc) => WorkoutModel.fromMap(doc.data())).toList();
  }

  Future<void> updateWorkout({
    required int id,
    required String name,
    required String description,
    required String type,
    int? targetDuration,
  }) async {
    await _db.collection('WORKOUT').doc(id.toString()).update({
      'NAME': name.trim(),
      'DESCRIPTION': description.trim(),
      'TYPE': type.trim(),
      'TARGET_DURATION': targetDuration,
    });
  }

  Future<void> deleteWorkout(int id) async {
    final batch = _db.firestore.batch();
    batch.delete(_db.collection('WORKOUT').doc(id.toString()));
    final logs = await _db
        .collection('WORKOUT_LOG')
        .where('WORKOUT_ID', isEqualTo: id)
        .get();
    for (final doc in logs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<int> logWorkoutSession({
    required int workoutId,
    required String date,
    required int durationMinutes,
    required int sessionsCount,
    String notes = '',
  }) async {
    final id = await _db.nextId('WORKOUT_LOG');
    await _db.collection('WORKOUT_LOG').doc(id.toString()).set({
      'LOG_ID': id,
      'WORKOUT_ID': workoutId,
      'DATE': date,
      'COMPLETED_AT': DateTime.now().toIso8601String(),
      'DURATION_MINUTES': durationMinutes,
      'SESSIONS_COUNT': sessionsCount,
      'NOTES': notes.trim(),
    });
    return id;
  }

  Future<void> updateWorkoutLog({
    required int logId,
    required int durationMinutes,
    required int sessionsCount,
    String notes = '',
  }) async {
    await _db.collection('WORKOUT_LOG').doc(logId.toString()).update({
      'DURATION_MINUTES': durationMinutes,
      'SESSIONS_COUNT': sessionsCount,
      'NOTES': notes.trim(),
    });
  }

  Future<void> deleteWorkoutLog(int logId) async {
    await _db.collection('WORKOUT_LOG').doc(logId.toString()).delete();
  }

  Future<List<WorkoutLogModel>> fetchAllLogs() async {
    final results = await Future.wait([
      _db.collection('WORKOUT_LOG').get(),
      _db.collection('WORKOUT').get(),
    ]);

    final Map<int, Map<String, dynamic>> workoutsById = {};
    for (final doc in results[1].docs) {
      final d = doc.data();
      final id = (d['WORKOUT_ID'] as num?)?.toInt();
      if (id != null) workoutsById[id] = d;
    }

    final List<WorkoutLogModel> logs = [];
    for (final doc in results[0].docs) {
      final row = Map<String, dynamic>.from(doc.data());
      final wId = (row['WORKOUT_ID'] as num?)?.toInt();
      final w = wId != null ? workoutsById[wId] : null;
      if (w == null) continue;
      row['NAME'] = w['NAME'];
      row['TYPE'] = w['TYPE'];
      logs.add(WorkoutLogModel.fromMap(row));
    }

    logs.sort((a, b) {
      final dateCmp = b.date.compareTo(a.date);
      if (dateCmp != 0) return dateCmp;
      return b.completedAt.compareTo(a.completedAt);
    });
    return logs;
  }

  // ---------------------------------------------------------------------------
  // Workout Tracker (exercises, workouts, workout_details)
  // ---------------------------------------------------------------------------

  Future<List<ExerciseItem>> fetchExercises() async {
    final snap = await _db.collection('exercises').get();
    final list =
        snap.docs.map((doc) => ExerciseItem.fromMap(doc.data())).toList();
    list.sort((a, b) {
      final catCmp = a.category.compareTo(b.category);
      if (catCmp != 0) return catCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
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
    final id = await _db.nextId('exercises');
    await _db.collection('exercises').doc(id.toString()).set({
      'id': id,
      'name': trimmed,
      'category': category.trim().isEmpty ? 'Other' : category.trim(),
      'is_custom': isCustom ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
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
    await _db.collection('exercises').doc(id.toString()).update({
      'name': trimmed,
      'category': category.trim().isEmpty ? 'Other' : category.trim(),
    });
  }

  Future<void> deleteExercise(int id) async {
    final refs = await _db
        .collection('workout_details')
        .where('exercise_id', isEqualTo: id)
        .get();
    if (refs.docs.isNotEmpty) {
      throw StateError(
        'This exercise is used in ${refs.docs.length} workout record(s) and cannot be deleted.',
      );
    }
    await _db.collection('exercises').doc(id.toString()).delete();
  }

  Future<int> _getOrCreateWorkoutId(String workoutDate) async {
    final existing = await _db
        .collection('workouts')
        .where('workout_date', isEqualTo: workoutDate)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      return (existing.docs.first.data()['id'] as num).toInt();
    }
    final nowIso = DateTime.now().toIso8601String();
    final id = await _db.nextId('workouts');
    await _db.collection('workouts').doc(id.toString()).set({
      'id': id,
      'workout_date': workoutDate,
      'notes': '',
      'status': DailyWorkoutStatus.unfinished.dbValue,
      'created_at': nowIso,
      'updated_at': nowIso,
    });
    return id;
  }

  Future<void> _recomputeWorkoutStatus(int workoutId) async {
    final snap = await _db
        .collection('workout_details')
        .where('workout_id', isEqualTo: workoutId)
        .get();

    String nextStatus = DailyWorkoutStatus.unfinished.dbValue;
    if (snap.docs.isNotEmpty) {
      int completed = 0;
      int skipped = 0;
      for (final doc in snap.docs) {
        final r = doc.data();
        if (((r['is_completed'] as num?)?.toInt() ?? 0) == 1) completed++;
        if (((r['is_skipped'] as num?)?.toInt() ?? 0) == 1) skipped++;
      }
      if (completed > 0 && (completed + skipped) == snap.docs.length) {
        nextStatus = DailyWorkoutStatus.completed.dbValue;
      } else if (completed > 0 || skipped > 0) {
        nextStatus = DailyWorkoutStatus.partial.dbValue;
      }
    }
    await _db.collection('workouts').doc(workoutId.toString()).update({
      'status': nextStatus,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<DailyWorkout>> fetchAllDailyWorkouts() async {
    final results = await Future.wait([
      _db.collection('workouts').get(),
      _db.collection('workout_details').get(),
      _db.collection('exercises').get(),
    ]);

    final workoutDocs = results[0].docs;
    if (workoutDocs.isEmpty) return [];

    final Map<int, Map<String, dynamic>> exerciseMap = {};
    for (final doc in results[2].docs) {
      final d = doc.data();
      final id = (d['id'] as num?)?.toInt();
      if (id != null) exerciseMap[id] = d;
    }

    final Map<int, List<WorkoutDetailItem>> detailsByWorkout = {};
    final detailRows = results[1].docs.map((d) => d.data()).toList()
      ..sort((a, b) =>
          ((a['id'] as num?)?.toInt() ?? 0)
              .compareTo((b['id'] as num?)?.toInt() ?? 0));

    for (final raw in detailRows) {
      final row = Map<String, dynamic>.from(raw);
      final exId = (row['exercise_id'] as num?)?.toInt();
      final ex = exId != null ? exerciseMap[exId] : null;
      if (ex == null) continue;
      row['exercise_name'] = ex['name'];
      row['exercise_category'] = ex['category'];
      final item = WorkoutDetailItem.fromMap(row);
      detailsByWorkout.putIfAbsent(item.workoutId, () => []).add(item);
    }

    final workouts = workoutDocs.map((doc) {
      final row = doc.data();
      final id = (row['id'] as num).toInt();
      return DailyWorkout.fromMap(
        row,
        details: detailsByWorkout[id] ?? const [],
      );
    }).toList();

    workouts.sort((a, b) {
      final dateCmp = b.workoutDate.compareTo(a.workoutDate);
      if (dateCmp != 0) return dateCmp;
      return b.id.compareTo(a.id);
    });
    return workouts;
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
    int resolvedExerciseId;
    if (exerciseId != null) {
      resolvedExerciseId = exerciseId;
    } else {
      final trimmed = (exerciseName ?? '').trim();
      if (trimmed.isEmpty) {
        throw ArgumentError('Exercise name cannot be empty.');
      }
      final allEx = await _db.collection('exercises').get();
      final match = allEx.docs.where((d) =>
          (d.data()['name'] ?? '').toString().toLowerCase() ==
          trimmed.toLowerCase());
      if (match.isNotEmpty) {
        resolvedExerciseId = (match.first.data()['id'] as num).toInt();
      } else {
        resolvedExerciseId = await addExercise(
          name: trimmed,
          category: exerciseCategory,
          isCustom: isCustomExercise,
        );
      }
    }

    final workoutId = await _getOrCreateWorkoutId(workoutDate);
    final safeTarget = measurementType == ExerciseMeasurementType.setsReps
        ? (sets < 1 ? 1 : sets).toDouble()
        : (targetValue <= 0 ? 1.0 : targetValue);

    final detailId = await _db.nextId('workout_details');
    await _db.collection('workout_details').doc(detailId.toString()).set({
      'id': detailId,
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
    await _recomputeWorkoutStatus(workoutId);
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

    await _db.collection('workout_details').doc(detailId.toString()).update({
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
    });
    await _recomputeWorkoutStatus(workoutId);
  }

  Future<void> deleteWorkoutDetail({
    required int detailId,
    required int workoutId,
  }) async {
    await _db.collection('workout_details').doc(detailId.toString()).delete();
    await _recomputeWorkoutStatus(workoutId);
  }

  Future<void> updateDailyWorkoutNotes({
    required String workoutDate,
    required String notes,
  }) async {
    final workoutId = await _getOrCreateWorkoutId(workoutDate);
    await _db.collection('workouts').doc(workoutId.toString()).update({
      'notes': notes.trim(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> markDailyWorkoutCompleted(int workoutId) async {
    final details = await _db
        .collection('workout_details')
        .where('workout_id', isEqualTo: workoutId)
        .get();
    final batch = _db.firestore.batch();
    for (final doc in details.docs) {
      final d = doc.data();
      if (((d['is_skipped'] as num?)?.toInt() ?? 0) == 0) {
        batch.update(doc.reference, {
          'is_completed': 1,
          'completed_value': d['target_value'] ?? 1.0,
        });
      }
    }
    batch.update(_db.collection('workouts').doc(workoutId.toString()), {
      'status': DailyWorkoutStatus.completed.dbValue,
      'updated_at': DateTime.now().toIso8601String(),
    });
    await batch.commit();
  }

  Future<int> copyWorkoutFromDate({
    required String sourceDate,
    required String targetDate,
  }) async {
    final sourceSnap = await _db
        .collection('workouts')
        .where('workout_date', isEqualTo: sourceDate)
        .limit(1)
        .get();
    if (sourceSnap.docs.isEmpty) {
      throw StateError('No workout found for $sourceDate.');
    }
    final sourceId = (sourceSnap.docs.first.data()['id'] as num).toInt();
    final detailsSnap = await _db
        .collection('workout_details')
        .where('workout_id', isEqualTo: sourceId)
        .get();
    if (detailsSnap.docs.isEmpty) {
      throw StateError('The selected workout has no exercises to copy.');
    }

    final sortedDetails = detailsSnap.docs.map((d) => d.data()).toList()
      ..sort((a, b) =>
          ((a['id'] as num?)?.toInt() ?? 0)
              .compareTo((b['id'] as num?)?.toInt() ?? 0));

    final targetId = await _getOrCreateWorkoutId(targetDate);
    final nowIso = DateTime.now().toIso8601String();
    int copiedCount = 0;

    for (final d in sortedDetails) {
      final newDetailId = await _db.nextId('workout_details');
      await _db.collection('workout_details').doc(newDetailId.toString()).set({
        'id': newDetailId,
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
    await _recomputeWorkoutStatus(targetId);
    return copiedCount;
  }

  Future<void> deleteDailyWorkout(int workoutId) async {
    final batch = _db.firestore.batch();
    batch.delete(_db.collection('workouts').doc(workoutId.toString()));
    final details = await _db
        .collection('workout_details')
        .where('workout_id', isEqualTo: workoutId)
        .get();
    for (final doc in details.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<List<WorkoutRewardItem>> fetchRewards() async {
    final snap = await _db.collection('workout_rewards').get();
    if (snap.docs.isEmpty) {
      final countersSnap = await _db.userDoc
          .collection('_meta')
          .doc('counters')
          .get();
      final alreadySeeded =
          (countersSnap.data()?['workout_rewards'] as num?)?.toInt() != null;
      if (!alreadySeeded) {
        await _seedDefaultRewards();
        final seededSnap = await _db.collection('workout_rewards').get();
        return _parseAndSortRewards(seededSnap.docs);
      }
      return [];
    }
    return _parseAndSortRewards(snap.docs);
  }

  List<WorkoutRewardItem> _parseAndSortRewards(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final items =
        docs.map((d) => WorkoutRewardItem.fromMap(d.data())).toList();
    items.sort((a, b) {
      final cmp = a.targetPoints.compareTo(b.targetPoints);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    return items;
  }

  Future<void> _seedDefaultRewards() async {
    final nowIso = DateTime.now().toIso8601String();
    const defaults = <(String, String, int)>[
      ('Eat my favourite food', '🍕', 100),
      ('Watch a movie', '🎬', 200),
      ('Buy something I like', '🛍️', 300),
    ];
    final batch = _db.firestore.batch();
    for (int i = 0; i < defaults.length; i++) {
      final id = i + 1;
      batch.set(_db.collection('workout_rewards').doc(id.toString()), {
        'id': id,
        'title': defaults[i].$1,
        'emoji': defaults[i].$2,
        'target_points': defaults[i].$3,
        'created_at': nowIso,
        'updated_at': nowIso,
      });
    }
    batch.set(
      _db.userDoc.collection('_meta').doc('counters'),
      {'workout_rewards': defaults.length},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<int> addReward({
    required String title,
    required String emoji,
    required int targetPoints,
  }) async {
    final id = await _db.nextId('workout_rewards');
    final nowIso = DateTime.now().toIso8601String();
    await _db.collection('workout_rewards').doc(id.toString()).set({
      'id': id,
      'title': title.trim(),
      'emoji': emoji.trim().isEmpty ? '🏆' : emoji.trim(),
      'target_points': targetPoints.clamp(1, 100000),
      'created_at': nowIso,
      'updated_at': nowIso,
    });
    return id;
  }

  Future<void> updateReward({
    required int id,
    required String title,
    required String emoji,
    required int targetPoints,
  }) async {
    await _db.collection('workout_rewards').doc(id.toString()).update({
      'title': title.trim(),
      'emoji': emoji.trim().isEmpty ? '🏆' : emoji.trim(),
      'target_points': targetPoints.clamp(1, 100000),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteReward(int id) async {
    await _db.collection('workout_rewards').doc(id.toString()).delete();
  }
}
