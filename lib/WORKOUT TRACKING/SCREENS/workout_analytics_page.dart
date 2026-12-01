import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';

class WorkoutAnalyticsPage extends StatefulWidget {
  const WorkoutAnalyticsPage({super.key});

  @override
  State<WorkoutAnalyticsPage> createState() => _WorkoutAnalyticsPageState();
}

class _WorkoutAnalyticsPageState extends State<WorkoutAnalyticsPage> {
  DateTime _heatmapMonth = DateTime(DateTime.now().year, DateTime.now().month);

  Color _statusColor(DayWorkoutStatus status, AppThemeColors colors) {
    switch (status) {
      case DayWorkoutStatus.completed:
        return colors.accent;
      case DayWorkoutStatus.partial:
        return colors.warning;
      case DayWorkoutStatus.missed:
        return colors.danger;
      case DayWorkoutStatus.upcoming:
        return colors.surfaceElevated;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          "Workout Analytics",
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: BlocBuilder<WorkoutBloc, WorkoutState>(
        builder: (context, state) {
          if (state is WorkoutLoading || state is WorkoutInitial) {
            return Center(
              child: CircularProgressIndicator(color: colors.accent),
            );
          }
          if (state is WorkoutError) {
            return EmptyStateCard(
              icon: Icons.error_outline_rounded,
              title: "Unable to Load Analytics",
              subtitle: state.message,
            );
          }
          final loaded = state as WorkoutLoaded;
          final analytics = loaded.analytics;
          final maxSessions = analytics.last7Days.fold<int>(
              1, (maxVal, pt) => pt.sessions > maxVal ? pt.sessions : maxVal);

          return ResponsiveBody(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(width * 0.04, 8, width * 0.04, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Streak & Consistency Hero
                FintechCard(
                  gradient: colors.heroGradient,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "Consistency Score",
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              "🔥 ${analytics.currentStreak} day streak",
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "${analytics.consistencyPercent.toStringAsFixed(1)}%",
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: "Current Streak",
                              value: "${analytics.currentStreak}d",
                              color: colors.accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              label: "Longest Streak",
                              value: "${analytics.longestStreak}d",
                              color: colors.accentCyan,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: "Total Sessions",
                              value: "${analytics.totalSessions}",
                              color: colors.accentSecondary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              label: "Total Duration",
                              value: "${analytics.totalDurationMinutes} min",
                              color: colors.warning,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Weekly & Monthly Summaries
                Row(
                  children: [
                    Expanded(
                      child: FintechCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Weekly Summary",
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "${analytics.weeklySessions} sessions",
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "${analytics.weeklyDurationMinutes} min total",
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FintechCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Monthly Summary",
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "${analytics.monthlySessions} sessions",
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "${analytics.monthlyDurationMinutes} min total",
                              style: TextStyle(
                                color: colors.accentCyan,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Completed vs Missed Summary
                FintechCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _CountPill(
                        label: "Completed Days",
                        count: analytics.completedDays,
                        color: colors.accent,
                      ),
                      _CountPill(
                        label: "Partial Days",
                        count: analytics.partialDays,
                        color: colors.warning,
                      ),
                      _CountPill(
                        label: "Missed Days",
                        count: analytics.missedDays,
                        color: colors.danger,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Daily Workout Activity Bar Chart (Last 7 Days)
                FintechCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "Daily Activity (Last 7 Days)",
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            "${analytics.totalWorkoutsCompleted} logs",
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 180,
                        child: BarChart(
                          BarChartData(
                            maxY: (maxSessions + 1).toDouble(),
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (v) => FlLine(
                                color: colors.border,
                                strokeWidth: 0.7,
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 28,
                                  interval: 1,
                                  getTitlesWidget: (val, meta) => Text(
                                    val.toInt().toString(),
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (val, meta) {
                                    final idx = val.toInt();
                                    if (idx < 0 ||
                                        idx >= analytics.last7Days.length) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        analytics.last7Days[idx].label,
                                        style: TextStyle(
                                          color: colors.textSecondary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            barGroups: [
                              for (int i = 0; i < analytics.last7Days.length; i++)
                                BarChartGroupData(
                                  x: i,
                                  barRods: [
                                    BarChartRodData(
                                      toY: analytics.last7Days[i].sessions
                                          .toDouble(),
                                      width: 20,
                                      borderRadius: BorderRadius.circular(6),
                                      color: _statusColor(
                                        analytics.last7Days[i].status,
                                        colors,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Calendar Activity Heatmap
                FintechCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "Activity Heatmap",
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _heatmapMonth = DateTime(
                                  _heatmapMonth.year,
                                  _heatmapMonth.month - 1,
                                );
                              });
                            },
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            DateFormat('MMM yyyy').format(_heatmapMonth),
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _heatmapMonth = DateTime(
                                  _heatmapMonth.year,
                                  _heatmapMonth.month + 1,
                                );
                              });
                            },
                            icon: Icon(
                              Icons.chevron_right_rounded,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildHeatmapGrid(analytics, colors),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 14,
                        runSpacing: 8,
                        children: [
                          _HeatmapLegend(
                              color: colors.accent, label: "Completed"),
                          _HeatmapLegend(
                              color: colors.warning, label: "Partial"),
                          _HeatmapLegend(
                              color: colors.danger, label: "Missed"),
                          _HeatmapLegend(
                              color: colors.surfaceElevated, label: "Upcoming"),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeatmapGrid(WorkoutAnalytics analytics, AppThemeColors colors) {
    final daysInMonth =
        DateTime(_heatmapMonth.year, _heatmapMonth.month + 1, 0).day;
    final firstWeekday =
        DateTime(_heatmapMonth.year, _heatmapMonth.month, 1).weekday; // 1=Mon
    final leadingEmpty = firstWeekday - 1;
    final today = WorkoutAnalytics.dateOnly(DateTime.now());

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
              .map((d) => SizedBox(
                    width: 34,
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: leadingEmpty + daysInMonth,
          itemBuilder: (context, index) {
            if (index < leadingEmpty) return const SizedBox.shrink();
            final dayNum = index - leadingEmpty + 1;
            final date =
                DateTime(_heatmapMonth.year, _heatmapMonth.month, dayNum);
            final key = WorkoutAnalytics.formatKey(date);
            final status = date.isAfter(today)
                ? DayWorkoutStatus.upcoming
                : (analytics.dayStatusMap[key] ?? DayWorkoutStatus.upcoming);
            final cellColor = _statusColor(status, colors);
            final bool isUpcoming = status == DayWorkoutStatus.upcoming;

            return GestureDetector(
              onTap: () {
                context
                    .read<WorkoutBloc>()
                    .add(SelectWorkoutDateEvent(date));
                Navigator.pop(context);
              },
              child: Container(
                decoration: BoxDecoration(
                  color: isUpcoming
                      ? colors.surfaceElevated
                      : cellColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isUpcoming
                        ? colors.border
                        : cellColor.withValues(alpha: 0.7),
                  ),
                ),
                child: Center(
                  child: Text(
                    "$dayNum",
                    style: TextStyle(
                      color: isUpcoming ? colors.textMuted : cellColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      children: [
        Text(
          "$count",
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _HeatmapLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _HeatmapLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
