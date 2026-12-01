import 'package:intl/intl.dart';

enum DayWorkoutStatus {
  completed,
  partial,
  missed,
  upcoming,
}

class WorkoutModel {
  final int id;
  final String name;
  final String description;
  final String type;
  final int? targetDuration;
  final String createdAt;

  const WorkoutModel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.targetDuration,
    required this.createdAt,
  });

  factory WorkoutModel.fromMap(Map<String, dynamic> map) {
    return WorkoutModel(
      id: (map['WORKOUT_ID'] as num).toInt(),
      name: (map['NAME'] ?? '').toString(),
      description: (map['DESCRIPTION'] ?? '').toString(),
      type: (map['TYPE'] ?? 'General').toString(),
      targetDuration: (map['TARGET_DURATION'] as num?)?.toInt(),
      createdAt: (map['CREATED_AT'] ?? '').toString(),
    );
  }
}

class WorkoutLogModel {
  final int logId;
  final int workoutId;
  final String workoutName;
  final String workoutType;
  final String date; // yyyy-MM-dd
  final String completedAt; // ISO-8601
  final int durationMinutes;
  final int sessionsCount;
  final String notes;

  const WorkoutLogModel({
    required this.logId,
    required this.workoutId,
    required this.workoutName,
    required this.workoutType,
    required this.date,
    required this.completedAt,
    required this.durationMinutes,
    required this.sessionsCount,
    required this.notes,
  });

  factory WorkoutLogModel.fromMap(Map<String, dynamic> map) {
    return WorkoutLogModel(
      logId: (map['LOG_ID'] as num).toInt(),
      workoutId: (map['WORKOUT_ID'] as num).toInt(),
      workoutName: (map['NAME'] ?? 'Workout').toString(),
      workoutType: (map['TYPE'] ?? 'General').toString(),
      date: (map['DATE'] ?? '').toString(),
      completedAt: (map['COMPLETED_AT'] ?? '').toString(),
      durationMinutes: (map['DURATION_MINUTES'] as num?)?.toInt() ?? 0,
      sessionsCount: (map['SESSIONS_COUNT'] as num?)?.toInt() ?? 1,
      notes: (map['NOTES'] ?? '').toString(),
    );
  }
}

class DailyActivityPoint {
  final String date;
  final String label;
  final int sessions;
  final int durationMinutes;
  final DayWorkoutStatus status;

  const DailyActivityPoint({
    required this.date,
    required this.label,
    required this.sessions,
    required this.durationMinutes,
    required this.status,
  });
}

class WorkoutAnalytics {
  final int totalWorkoutsCompleted;
  final int totalSessions;
  final int totalDurationMinutes;
  final int currentStreak;
  final int longestStreak;
  final double consistencyPercent;
  final int completedDays;
  final int partialDays;
  final int missedDays;
  final int weeklySessions;
  final int weeklyDurationMinutes;
  final int monthlySessions;
  final int monthlyDurationMinutes;
  final List<DailyActivityPoint> last7Days;
  final Map<String, DayWorkoutStatus> dayStatusMap;
  final Map<String, int> daySessionCountMap;

  const WorkoutAnalytics({
    required this.totalWorkoutsCompleted,
    required this.totalSessions,
    required this.totalDurationMinutes,
    required this.currentStreak,
    required this.longestStreak,
    required this.consistencyPercent,
    required this.completedDays,
    required this.partialDays,
    required this.missedDays,
    required this.weeklySessions,
    required this.weeklyDurationMinutes,
    required this.monthlySessions,
    required this.monthlyDurationMinutes,
    required this.last7Days,
    required this.dayStatusMap,
    required this.daySessionCountMap,
  });

  static String formatKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  factory WorkoutAnalytics.compute({
    required List<WorkoutModel> workouts,
    required List<WorkoutLogModel> logs,
    DateTime? referenceDate,
  }) {
    final today = dateOnly(referenceDate ?? DateTime.now());
    final todayKey = formatKey(today);

    final Map<String, List<WorkoutLogModel>> logsByDate = {};
    int totalSessions = 0;
    int totalDuration = 0;

    for (final log in logs) {
      logsByDate.putIfAbsent(log.date, () => []).add(log);
      totalSessions += log.sessionsCount;
      totalDuration += log.durationMinutes;
    }

    // Determine tracking start date (earliest workout createdAt or earliest log, capped at today)
    DateTime trackingStart = today;
    for (final w in workouts) {
      final parsed = DateTime.tryParse(w.createdAt);
      if (parsed != null) {
        final d = dateOnly(parsed);
        if (d.isBefore(trackingStart)) trackingStart = d;
      }
    }
    for (final log in logs) {
      final parsed = DateTime.tryParse(log.date);
      if (parsed != null) {
        final d = dateOnly(parsed);
        if (d.isBefore(trackingStart)) trackingStart = d;
      }
    }

    DayWorkoutStatus statusForDate(DateTime day) {
      final d = dateOnly(day);
      if (d.isAfter(today)) return DayWorkoutStatus.upcoming;
      final key = formatKey(d);
      final dayLogs = logsByDate[key];
      if (dayLogs == null || dayLogs.isEmpty) {
        if (d.isBefore(trackingStart)) return DayWorkoutStatus.upcoming;
        return DayWorkoutStatus.missed;
      }
      if (workouts.length <= 1) return DayWorkoutStatus.completed;
      final distinctWorkouts = dayLogs.map((l) => l.workoutId).toSet().length;
      if (distinctWorkouts >= workouts.length) {
        return DayWorkoutStatus.completed;
      }
      return DayWorkoutStatus.partial;
    }

    final Map<String, DayWorkoutStatus> dayStatusMap = {};
    final Map<String, int> daySessionCountMap = {};

    int completedDays = 0;
    int partialDays = 0;
    int missedDays = 0;

    final int totalTrackedDays = workouts.isEmpty && logs.isEmpty
        ? 0
        : today.difference(trackingStart).inDays + 1;

    for (int i = 0; i < totalTrackedDays; i++) {
      final d = trackingStart.add(Duration(days: i));
      final key = formatKey(d);
      final status = statusForDate(d);
      dayStatusMap[key] = status;
      final dayLogs = logsByDate[key] ?? const [];
      daySessionCountMap[key] =
          dayLogs.fold<int>(0, (sum, item) => sum + item.sessionsCount);

      if (status == DayWorkoutStatus.completed) {
        completedDays++;
      } else if (status == DayWorkoutStatus.partial) {
        partialDays++;
      } else if (status == DayWorkoutStatus.missed) {
        missedDays++;
      }
    }

    // Also populate any logs outside trackingStart if any
    for (final entry in logsByDate.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed != null) {
        dayStatusMap.putIfAbsent(entry.key, () => statusForDate(parsed));
        daySessionCountMap.putIfAbsent(
          entry.key,
          () => entry.value.fold<int>(0, (s, l) => s + l.sessionsCount),
        );
      }
    }

    // Consistency %: days with at least one workout / total tracked days
    final int activeDays = completedDays + partialDays;
    final double consistency = totalTrackedDays > 0
        ? (activeDays / totalTrackedDays) * 100.0
        : 0.0;

    // Streaks (active day = completed or partial)
    int longestStreak = 0;
    int running = 0;
    for (int i = 0; i < totalTrackedDays; i++) {
      final key = formatKey(trackingStart.add(Duration(days: i)));
      final st = dayStatusMap[key];
      if (st == DayWorkoutStatus.completed || st == DayWorkoutStatus.partial) {
        running++;
        if (running > longestStreak) longestStreak = running;
      } else {
        running = 0;
      }
    }

    int currentStreak = 0;
    DateTime cursor = today;
    // If today has no workout yet, check streak ending yesterday
    if (!(dayStatusMap[todayKey] == DayWorkoutStatus.completed ||
        dayStatusMap[todayKey] == DayWorkoutStatus.partial)) {
      cursor = today.subtract(const Duration(days: 1));
    }
    while (!cursor.isBefore(trackingStart)) {
      final st = dayStatusMap[formatKey(cursor)];
      if (st == DayWorkoutStatus.completed || st == DayWorkoutStatus.partial) {
        currentStreak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    // Last 7 days
    final List<DailyActivityPoint> last7Days = [];
    int weeklySessions = 0;
    int weeklyDuration = 0;
    for (int i = 6; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final key = formatKey(d);
      final dayLogs = logsByDate[key] ?? const [];
      final sessions = dayLogs.fold<int>(0, (s, l) => s + l.sessionsCount);
      final duration = dayLogs.fold<int>(0, (s, l) => s + l.durationMinutes);
      weeklySessions += sessions;
      weeklyDuration += duration;
      last7Days.add(
        DailyActivityPoint(
          date: key,
          label: DateFormat('E').format(d),
          sessions: sessions,
          durationMinutes: duration,
          status: statusForDate(d),
        ),
      );
    }

    // Current month summary
    int monthlySessions = 0;
    int monthlyDuration = 0;
    final monthPrefix = DateFormat('yyyy-MM-').format(today);
    for (final log in logs) {
      if (log.date.startsWith(monthPrefix)) {
        monthlySessions += log.sessionsCount;
        monthlyDuration += log.durationMinutes;
      }
    }

    return WorkoutAnalytics(
      totalWorkoutsCompleted: logs.length,
      totalSessions: totalSessions,
      totalDurationMinutes: totalDuration,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      consistencyPercent:
          (consistency.isNaN || !consistency.isFinite) ? 0.0 : consistency,
      completedDays: completedDays,
      partialDays: partialDays,
      missedDays: missedDays,
      weeklySessions: weeklySessions,
      weeklyDurationMinutes: weeklyDuration,
      monthlySessions: monthlySessions,
      monthlyDurationMinutes: monthlyDuration,
      last7Days: last7Days,
      dayStatusMap: dayStatusMap,
      daySessionCountMap: daySessionCountMap,
    );
  }
}
