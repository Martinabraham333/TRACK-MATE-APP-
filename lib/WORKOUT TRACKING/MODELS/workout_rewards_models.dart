import 'package:intl/intl.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';

const List<String> kRewardEmojiPresets = [
  '🍕',
  '🎬',
  '🛍️',
  '☕',
  '🎮',
  '🍰',
  '🎧',
  '🏖️',
  '🏆',
  '💪',
];

class WorkoutRewardItem {
  final int id;
  final String title;
  final String emoji;
  final int targetPoints;
  final String createdAt;
  final String updatedAt;

  const WorkoutRewardItem({
    required this.id,
    required this.title,
    required this.emoji,
    required this.targetPoints,
    required this.createdAt,
    required this.updatedAt,
  });

  bool isUnlocked(int weeklyPoints) => weeklyPoints >= targetPoints;

  double progressRatio(int weeklyPoints) {
    if (targetPoints <= 0) return 1.0;
    return (weeklyPoints / targetPoints).clamp(0.0, 1.0);
  }

  factory WorkoutRewardItem.fromMap(Map<String, dynamic> map) {
    final rawEmoji = (map['emoji'] ?? '🏆').toString().trim();
    return WorkoutRewardItem(
      id: (map['id'] as num).toInt(),
      title: (map['title'] ?? '').toString(),
      emoji: rawEmoji.isEmpty ? '🏆' : rawEmoji,
      targetPoints: ((map['target_points'] as num?)?.toInt() ?? 100).clamp(1, 100000),
      createdAt: (map['created_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
    );
  }
}

class WorkoutLevelInfo {
  final int levelNumber;
  final String title;
  final int minPoints;
  final int? nextLevelPoints;
  final int currentPoints;

  const WorkoutLevelInfo({
    required this.levelNumber,
    required this.title,
    required this.minPoints,
    required this.nextLevelPoints,
    required this.currentPoints,
  });

  int get pointsToNext =>
      nextLevelPoints == null ? 0 : (nextLevelPoints! - currentPoints).clamp(0, 999999);

  double get progressRatio {
    if (nextLevelPoints == null) return 1.0;
    final span = nextLevelPoints! - minPoints;
    if (span <= 0) return 1.0;
    return ((currentPoints - minPoints) / span).clamp(0.0, 1.0);
  }

  String get nextLevelHint {
    if (nextLevelPoints == null) {
      return 'Top level reached this week!';
    }
    return '$pointsToNext points remaining for the next level.';
  }

  static WorkoutLevelInfo fromPoints(int points) {
    final p = points < 0 ? 0 : points;
    if (p >= 500) {
      return WorkoutLevelInfo(
        levelNumber: 5,
        title: 'Legend',
        minPoints: 500,
        nextLevelPoints: null,
        currentPoints: p,
      );
    }
    if (p >= 300) {
      return WorkoutLevelInfo(
        levelNumber: 4,
        title: 'Superstar',
        minPoints: 300,
        nextLevelPoints: 500,
        currentPoints: p,
      );
    }
    if (p >= 200) {
      return WorkoutLevelInfo(
        levelNumber: 3,
        title: 'Champion',
        minPoints: 200,
        nextLevelPoints: 300,
        currentPoints: p,
      );
    }
    if (p >= 100) {
      return WorkoutLevelInfo(
        levelNumber: 2,
        title: 'Active',
        minPoints: 100,
        nextLevelPoints: 200,
        currentPoints: p,
      );
    }
    return WorkoutLevelInfo(
      levelNumber: 1,
      title: 'Beginner',
      minPoints: 0,
      nextLevelPoints: 100,
      currentPoints: p,
    );
  }
}

class WeeklyPointsSummary {
  final DateTime weekStart;
  final DateTime weekEnd;
  final int totalPoints;
  final int completedWorkouts;
  final int doubleWorkoutDays;
  final bool streakBonusAwarded;
  final int activeDaysCount;
  final WorkoutLevelInfo level;

  const WeeklyPointsSummary({
    required this.weekStart,
    required this.weekEnd,
    required this.totalPoints,
    required this.completedWorkouts,
    required this.doubleWorkoutDays,
    required this.streakBonusAwarded,
    required this.activeDaysCount,
    required this.level,
  });

  String get weekRangeLabel {
    final fmt = DateFormat('MMM d');
    return '${fmt.format(weekStart)} – ${fmt.format(weekEnd)}';
  }

  static DateTime startOfWeek(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }

  static WeeklyPointsSummary computeForWeek({
    required DateTime weekStart,
    required Map<String, int> workoutsPerDay,
  }) {
    final start = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final end = start.add(const Duration(days: 6));

    int totalWorkouts = 0;
    int doubleDays = 0;
    int activeDays = 0;
    int currentStreak = 0;
    int maxStreakInWeek = 0;

    for (int i = 0; i < 7; i++) {
      final day = start.add(Duration(days: i));
      final key = WorkoutProgressStats.formatDateKey(day);
      final count = workoutsPerDay[key] ?? 0;
      if (count > 0) {
        activeDays++;
        totalWorkouts += count;
        if (count >= 2) {
          doubleDays++;
        }
        currentStreak++;
        if (currentStreak > maxStreakInWeek) {
          maxStreakInWeek = currentStreak;
        }
      } else {
        currentStreak = 0;
      }
    }

    final bool streakBonus = maxStreakInWeek >= 5;
    final int points =
        (totalWorkouts * 10) + (doubleDays * 5) + (streakBonus ? 20 : 0);

    return WeeklyPointsSummary(
      weekStart: start,
      weekEnd: end,
      totalPoints: points,
      completedWorkouts: totalWorkouts,
      doubleWorkoutDays: doubleDays,
      streakBonusAwarded: streakBonus,
      activeDaysCount: activeDays,
      level: WorkoutLevelInfo.fromPoints(points),
    );
  }

  /// Builds a map of `yyyy-MM-dd` -> completed workout count from both
  /// `DailyWorkout` records and legacy `WorkoutLog` entries, without
  /// double-counting the same day.
  static Map<String, int> buildDailyWorkoutCounts({
    required List<DailyWorkout> dailyWorkouts,
    required List<WorkoutLogModel> logs,
  }) {
    final Map<String, int> dailyCounts = {};
    for (final w in dailyWorkouts) {
      if (w.status == DailyWorkoutStatus.completed || w.completedCount > 0) {
        final prev = dailyCounts[w.workoutDate] ?? 0;
        dailyCounts[w.workoutDate] = prev + 1;
      }
    }

    final Map<String, int> logCounts = {};
    for (final log in logs) {
      final sessions = log.sessionsCount > 0 ? log.sessionsCount : 1;
      logCounts[log.date] = (logCounts[log.date] ?? 0) + sessions;
    }

    final Set<String> allKeys = {...dailyCounts.keys, ...logCounts.keys};
    final Map<String, int> merged = {};
    for (final key in allKeys) {
      final d = dailyCounts[key] ?? 0;
      final l = logCounts[key] ?? 0;
      merged[key] = d > l ? d : l;
    }
    return merged;
  }

  static ({
    WeeklyPointsSummary currentWeek,
    List<WeeklyPointsSummary> previousWeeks,
  }) buildWeeklySummaries({
    required List<DailyWorkout> dailyWorkouts,
    required List<WorkoutLogModel> logs,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final currentWeekStart = startOfWeek(today);
    final countsByDay = buildDailyWorkoutCounts(
      dailyWorkouts: dailyWorkouts,
      logs: logs,
    );

    final currentWeek = computeForWeek(
      weekStart: currentWeekStart,
      workoutsPerDay: countsByDay,
    );

    final Set<DateTime> pastWeekStarts = {};
    for (final entry in countsByDay.entries) {
      if (entry.value <= 0) continue;
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      final wkStart = startOfWeek(parsed);
      if (wkStart.isBefore(currentWeekStart)) {
        pastWeekStarts.add(wkStart);
      }
    }

    final sortedStarts = pastWeekStarts.toList()
      ..sort((a, b) => b.compareTo(a));
    final previousWeeks = sortedStarts
        .map((wk) => computeForWeek(weekStart: wk, workoutsPerDay: countsByDay))
        .toList();

    return (currentWeek: currentWeek, previousWeeks: previousWeeks);
  }
}
