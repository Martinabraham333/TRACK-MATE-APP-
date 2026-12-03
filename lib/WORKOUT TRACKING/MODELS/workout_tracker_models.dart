import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const List<String> kExerciseCategories = [
  'Chest',
  'Back',
  'Shoulders',
  'Arms',
  'Legs',
  'Abs',
  'Cardio',
  'Other',
];

enum ExerciseMeasurementType {
  reps,
  distanceKm,
  durationSec,
  durationMin,
  setsReps,
}

extension ExerciseMeasurementTypeX on ExerciseMeasurementType {
  String get dbValue {
    switch (this) {
      case ExerciseMeasurementType.reps:
        return 'reps';
      case ExerciseMeasurementType.distanceKm:
        return 'distance_km';
      case ExerciseMeasurementType.durationSec:
        return 'duration_sec';
      case ExerciseMeasurementType.durationMin:
        return 'duration_min';
      case ExerciseMeasurementType.setsReps:
        return 'sets_reps';
    }
  }

  String get displayLabel {
    switch (this) {
      case ExerciseMeasurementType.reps:
        return 'Repetitions';
      case ExerciseMeasurementType.distanceKm:
        return 'Distance (km)';
      case ExerciseMeasurementType.durationSec:
        return 'Duration (sec)';
      case ExerciseMeasurementType.durationMin:
        return 'Duration (min)';
      case ExerciseMeasurementType.setsReps:
        return 'Sets, Reps & Weight';
    }
  }

  String get unitLabel {
    switch (this) {
      case ExerciseMeasurementType.reps:
        return 'repetitions';
      case ExerciseMeasurementType.distanceKm:
        return 'km';
      case ExerciseMeasurementType.durationSec:
        return 'seconds';
      case ExerciseMeasurementType.durationMin:
        return 'minutes';
      case ExerciseMeasurementType.setsReps:
        return 'sets';
    }
  }

  static ExerciseMeasurementType fromDb(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'distance_km':
        return ExerciseMeasurementType.distanceKm;
      case 'duration_sec':
        return ExerciseMeasurementType.durationSec;
      case 'duration_min':
        return ExerciseMeasurementType.durationMin;
      case 'sets_reps':
        return ExerciseMeasurementType.setsReps;
      case 'reps':
      default:
        return ExerciseMeasurementType.reps;
    }
  }
}

class ExercisePresetSpec {
  final String name;
  final String defaultCategory;
  final IconData icon;
  final List<ExerciseMeasurementType> allowedMeasurements;
  final double defaultTarget;

  const ExercisePresetSpec({
    required this.name,
    required this.defaultCategory,
    required this.icon,
    required this.allowedMeasurements,
    required this.defaultTarget,
  });
}

const List<ExercisePresetSpec> kSimpleExercisePresets = [
  ExercisePresetSpec(
    name: 'Jumping Jacks',
    defaultCategory: 'Cardio',
    icon: Icons.accessibility_new_rounded,
    allowedMeasurements: [ExerciseMeasurementType.reps],
    defaultTarget: 100,
  ),
  ExercisePresetSpec(
    name: 'Running',
    defaultCategory: 'Cardio',
    icon: Icons.directions_run_rounded,
    allowedMeasurements: [
      ExerciseMeasurementType.distanceKm,
      ExerciseMeasurementType.durationMin,
    ],
    defaultTarget: 2,
  ),
  ExercisePresetSpec(
    name: 'Walking',
    defaultCategory: 'Cardio',
    icon: Icons.directions_walk_rounded,
    allowedMeasurements: [
      ExerciseMeasurementType.distanceKm,
      ExerciseMeasurementType.durationMin,
    ],
    defaultTarget: 3,
  ),
  ExercisePresetSpec(
    name: 'Weight Lifting',
    defaultCategory: 'Chest',
    icon: Icons.fitness_center_rounded,
    allowedMeasurements: [ExerciseMeasurementType.setsReps],
    defaultTarget: 3,
  ),
  ExercisePresetSpec(
    name: 'Push-ups',
    defaultCategory: 'Chest',
    icon: Icons.sports_gymnastics_rounded,
    allowedMeasurements: [ExerciseMeasurementType.reps],
    defaultTarget: 30,
  ),
  ExercisePresetSpec(
    name: 'Squats',
    defaultCategory: 'Legs',
    icon: Icons.airline_seat_legroom_extra_rounded,
    allowedMeasurements: [ExerciseMeasurementType.reps],
    defaultTarget: 40,
  ),
  ExercisePresetSpec(
    name: 'Plank',
    defaultCategory: 'Abs',
    icon: Icons.timer_rounded,
    allowedMeasurements: [
      ExerciseMeasurementType.durationSec,
      ExerciseMeasurementType.durationMin,
    ],
    defaultTarget: 60,
  ),
  ExercisePresetSpec(
    name: 'Cycling',
    defaultCategory: 'Cardio',
    icon: Icons.directions_bike_rounded,
    allowedMeasurements: [
      ExerciseMeasurementType.distanceKm,
      ExerciseMeasurementType.durationMin,
    ],
    defaultTarget: 5,
  ),
  ExercisePresetSpec(
    name: 'Skipping',
    defaultCategory: 'Cardio',
    icon: Icons.loop_rounded,
    allowedMeasurements: [
      ExerciseMeasurementType.reps,
      ExerciseMeasurementType.durationMin,
    ],
    defaultTarget: 100,
  ),
  ExercisePresetSpec(
    name: 'Sit-ups',
    defaultCategory: 'Abs',
    icon: Icons.self_improvement_rounded,
    allowedMeasurements: [ExerciseMeasurementType.reps],
    defaultTarget: 30,
  ),
  ExercisePresetSpec(
    name: 'Yoga',
    defaultCategory: 'Other',
    icon: Icons.spa_rounded,
    allowedMeasurements: [ExerciseMeasurementType.durationMin],
    defaultTarget: 20,
  ),
];

ExercisePresetSpec? findExercisePreset(String name) {
  final lower = name.trim().toLowerCase();
  for (final p in kSimpleExercisePresets) {
    if (p.name.toLowerCase() == lower) return p;
  }
  return null;
}

IconData iconForExercise(String name) {
  final preset = findExercisePreset(name);
  if (preset != null) return preset.icon;
  return Icons.fitness_center_rounded;
}

String formatWorkoutNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  final s = value.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

enum DailyWorkoutStatus {
  notStarted,
  unfinished,
  partial,
  completed,
}

extension DailyWorkoutStatusX on DailyWorkoutStatus {
  String get dbValue {
    switch (this) {
      case DailyWorkoutStatus.notStarted:
        return 'not_started';
      case DailyWorkoutStatus.unfinished:
        return 'unfinished';
      case DailyWorkoutStatus.partial:
        return 'partial';
      case DailyWorkoutStatus.completed:
        return 'completed';
    }
  }

  String get label {
    switch (this) {
      case DailyWorkoutStatus.notStarted:
        return 'Not Started';
      case DailyWorkoutStatus.unfinished:
        return 'Unfinished';
      case DailyWorkoutStatus.partial:
        return 'Partial';
      case DailyWorkoutStatus.completed:
        return 'Completed';
    }
  }

  static DailyWorkoutStatus fromDb(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'completed':
        return DailyWorkoutStatus.completed;
      case 'partial':
        return DailyWorkoutStatus.partial;
      case 'unfinished':
        return DailyWorkoutStatus.unfinished;
      default:
        return DailyWorkoutStatus.notStarted;
    }
  }
}

class ExerciseItem {
  final int id;
  final String name;
  final String category;
  final bool isCustom;
  final String createdAt;

  const ExerciseItem({
    required this.id,
    required this.name,
    required this.category,
    required this.isCustom,
    required this.createdAt,
  });

  factory ExerciseItem.fromMap(Map<String, dynamic> map) {
    return ExerciseItem(
      id: (map['id'] as num).toInt(),
      name: (map['name'] ?? '').toString(),
      category: (map['category'] ?? 'Other').toString(),
      isCustom: ((map['is_custom'] as num?)?.toInt() ?? 0) == 1,
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class WorkoutDetailItem {
  final int id;
  final int workoutId;
  final int exerciseId;
  final String exerciseName;
  final String exerciseCategory;
  final int sets;
  final int reps;
  final double weight;
  final ExerciseMeasurementType measurementType;
  final double targetValue;
  final double completedValue;
  final bool isCompleted;
  final bool isSkipped;
  final String createdAt;

  const WorkoutDetailItem({
    required this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.exerciseName,
    required this.exerciseCategory,
    required this.sets,
    required this.reps,
    required this.weight,
    this.measurementType = ExerciseMeasurementType.setsReps,
    this.targetValue = 3,
    this.completedValue = 0,
    required this.isCompleted,
    required this.isSkipped,
    required this.createdAt,
  });

  double get effectiveTarget =>
      measurementType == ExerciseMeasurementType.setsReps
          ? sets.toDouble()
          : (targetValue > 0 ? targetValue : 1.0);

  double get progressRatio {
    if (isCompleted) return 1.0;
    final t = effectiveTarget;
    if (t <= 0) return 0.0;
    return (completedValue / t).clamp(0.0, 1.0);
  }

  String get targetSummary {
    switch (measurementType) {
      case ExerciseMeasurementType.reps:
        final unit =
            exerciseName.toLowerCase() == 'skipping' ? 'jumps' : 'repetitions';
        return '${formatWorkoutNumber(effectiveTarget)} $unit';
      case ExerciseMeasurementType.distanceKm:
        return '${formatWorkoutNumber(effectiveTarget)} km';
      case ExerciseMeasurementType.durationSec:
        return '${formatWorkoutNumber(effectiveTarget)} seconds';
      case ExerciseMeasurementType.durationMin:
        return '${formatWorkoutNumber(effectiveTarget)} minutes';
      case ExerciseMeasurementType.setsReps:
        final w = weight > 0 ? ' • ${formatWorkoutNumber(weight)} kg' : '';
        return '$sets sets × $reps reps$w';
    }
  }

  String get completedSummary {
    final compStr = formatWorkoutNumber(completedValue);
    final tgtStr = formatWorkoutNumber(effectiveTarget);
    switch (measurementType) {
      case ExerciseMeasurementType.reps:
        final unit =
            exerciseName.toLowerCase() == 'skipping' ? 'jumps' : 'reps';
        return '$compStr / $tgtStr $unit';
      case ExerciseMeasurementType.distanceKm:
        return '$compStr / $tgtStr km';
      case ExerciseMeasurementType.durationSec:
        return '$compStr / $tgtStr seconds';
      case ExerciseMeasurementType.durationMin:
        return '$compStr / $tgtStr minutes';
      case ExerciseMeasurementType.setsReps:
        final doneSets = completedValue.round().clamp(0, sets);
        final remaining = (sets - doneSets).clamp(0, sets);
        return '$doneSets / $sets sets ($remaining remaining)';
    }
  }

  factory WorkoutDetailItem.fromMap(Map<String, dynamic> map) {
    final sets = (map['sets'] as num?)?.toInt() ?? 3;
    final reps = (map['reps'] as num?)?.toInt() ?? 10;
    final rawType = map['measurement_type']?.toString();
    final mType = ExerciseMeasurementTypeX.fromDb(rawType);
    final rawTarget = (map['target_value'] as num?)?.toDouble();
    final targetVal = rawTarget ??
        (mType == ExerciseMeasurementType.setsReps ? sets.toDouble() : reps.toDouble());
    final completedVal = (map['completed_value'] as num?)?.toDouble() ?? 0.0;
    final isComp = ((map['is_completed'] as num?)?.toInt() ?? 0) == 1;

    return WorkoutDetailItem(
      id: (map['id'] as num).toInt(),
      workoutId: (map['workout_id'] as num).toInt(),
      exerciseId: (map['exercise_id'] as num).toInt(),
      exerciseName: (map['exercise_name'] ?? 'Exercise').toString(),
      exerciseCategory: (map['exercise_category'] ?? 'Other').toString(),
      sets: sets,
      reps: reps,
      weight: (map['weight'] as num?)?.toDouble() ?? 0.0,
      measurementType: mType,
      targetValue: targetVal,
      completedValue: isComp && completedVal <= 0 ? targetVal : completedVal,
      isCompleted: isComp,
      isSkipped: ((map['is_skipped'] as num?)?.toInt() ?? 0) == 1,
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}

class DailyWorkout {
  final int id;
  final String workoutDate; // yyyy-MM-dd
  final String notes;
  final DailyWorkoutStatus status;
  final String createdAt;
  final String updatedAt;
  final List<WorkoutDetailItem> details;

  const DailyWorkout({
    required this.id,
    required this.workoutDate,
    required this.notes,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.details,
  });

  int get completedCount => details.where((d) => d.isCompleted).length;
  int get skippedCount => details.where((d) => d.isSkipped).length;
  int get totalCount => details.length;

  factory DailyWorkout.fromMap(
    Map<String, dynamic> map, {
    List<WorkoutDetailItem> details = const [],
  }) {
    return DailyWorkout(
      id: (map['id'] as num).toInt(),
      workoutDate: (map['workout_date'] ?? '').toString(),
      notes: (map['notes'] ?? '').toString(),
      status: DailyWorkoutStatusX.fromDb(map['status']?.toString()),
      createdAt: (map['created_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
      details: details,
    );
  }

  static DailyWorkoutStatus deriveStatus(List<WorkoutDetailItem> items) {
    if (items.isEmpty) return DailyWorkoutStatus.unfinished;
    final completed = items.where((d) => d.isCompleted).length;
    final skipped = items.where((d) => d.isSkipped).length;
    if (completed > 0 && (completed + skipped) == items.length) {
      return DailyWorkoutStatus.completed;
    }
    if (completed > 0 || skipped > 0) {
      return DailyWorkoutStatus.partial;
    }
    return DailyWorkoutStatus.unfinished;
  }
}

class WorkoutPeriodSummary {
  final String label;
  final int completedWorkouts;
  final int totalExercises;

  const WorkoutPeriodSummary({
    required this.label,
    required this.completedWorkouts,
    required this.totalExercises,
  });
}

class WorkoutProgressStats {
  final int totalWorkoutDays;
  final int thisWeekCount;
  final int thisMonthCount;
  final int currentStreak;
  final List<WorkoutPeriodSummary> weeklySummaries;
  final List<WorkoutPeriodSummary> monthlySummaries;

  const WorkoutProgressStats({
    required this.totalWorkoutDays,
    required this.thisWeekCount,
    required this.thisMonthCount,
    required this.currentStreak,
    required this.weeklySummaries,
    required this.monthlySummaries,
  });

  static String formatDateKey(DateTime dt) =>
      DateFormat('yyyy-MM-dd').format(DateTime(dt.year, dt.month, dt.day));

  factory WorkoutProgressStats.fromWorkouts(
    List<DailyWorkout> workouts, {
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
    final startOfMonth = DateTime(today.year, today.month, 1);

    final activeWorkouts = workouts.where(
      (w) =>
          w.status == DailyWorkoutStatus.completed ||
          w.status == DailyWorkoutStatus.partial,
    );

    final Set<String> activeDateKeys = {};
    final Map<String, DailyWorkout> byDate = {};
    int weekCount = 0;
    int monthCount = 0;

    for (final w in activeWorkouts) {
      final parsed = DateTime.tryParse(w.workoutDate);
      if (parsed == null) continue;
      final d = DateTime(parsed.year, parsed.month, parsed.day);
      final key = formatDateKey(d);
      activeDateKeys.add(key);
      byDate[key] = w;

      if (!d.isBefore(startOfWeek) && !d.isAfter(today)) {
        weekCount++;
      }
      if (!d.isBefore(startOfMonth) && !d.isAfter(today)) {
        monthCount++;
      }
    }

    // Current streak: consecutive days ending today (or yesterday if today not yet done)
    int streak = 0;
    DateTime cursor = today;
    if (!activeDateKeys.contains(formatDateKey(cursor))) {
      cursor = today.subtract(const Duration(days: 1));
    }
    while (activeDateKeys.contains(formatDateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Weekly summary: last 4 weeks (oldest -> newest)
    final List<WorkoutPeriodSummary> weekly = [];
    for (int i = 3; i >= 0; i--) {
      final wkStart = startOfWeek.subtract(Duration(days: i * 7));
      final wkEnd = wkStart.add(const Duration(days: 6));
      int count = 0;
      int exercisesDone = 0;
      for (final w in activeWorkouts) {
        final d = DateTime.tryParse(w.workoutDate);
        if (d == null) continue;
        final dayOnly = DateTime(d.year, d.month, d.day);
        if (!dayOnly.isBefore(wkStart) && !dayOnly.isAfter(wkEnd)) {
          count++;
          exercisesDone += w.completedCount;
        }
      }
      final label = i == 0
          ? 'This Wk'
          : DateFormat('MMM d').format(wkStart);
      weekly.add(
        WorkoutPeriodSummary(
          label: label,
          completedWorkouts: count,
          totalExercises: exercisesDone,
        ),
      );
    }

    // Monthly summary: last 6 months (oldest -> newest)
    final List<WorkoutPeriodSummary> monthly = [];
    for (int i = 5; i >= 0; i--) {
      final mDate = DateTime(today.year, today.month - i, 1);
      int count = 0;
      int exercisesDone = 0;
      for (final w in activeWorkouts) {
        final d = DateTime.tryParse(w.workoutDate);
        if (d == null) continue;
        if (d.year == mDate.year && d.month == mDate.month) {
          count++;
          exercisesDone += w.completedCount;
        }
      }
      monthly.add(
        WorkoutPeriodSummary(
          label: DateFormat('MMM').format(mDate),
          completedWorkouts: count,
          totalExercises: exercisesDone,
        ),
      );
    }

    return WorkoutProgressStats(
      totalWorkoutDays: activeDateKeys.length,
      thisWeekCount: weekCount,
      thisMonthCount: monthCount,
      currentStreak: streak,
      weeklySummaries: weekly,
      monthlySummaries: monthly,
    );
  }
}
