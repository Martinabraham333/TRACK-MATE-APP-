import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_rewards_models.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  @override
  void initState() {
    super.initState();
    context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
  }

  String _todayKey() => WorkoutProgressStats.formatDateKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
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
            'Workout Tracker',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          bottom: TabBar(
            indicatorColor: colors.accent,
            labelColor: colors.accent,
            unselectedLabelColor: colors.textSecondary,
            labelStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
            tabs: const [
              Tab(text: 'Today'),
              Tab(text: 'History'),
              Tab(text: 'Rewards'),
            ],
          ),
        ),
        body: BlocConsumer<WorkoutBloc, WorkoutState>(
          listener: (context, state) {
            if (state is WorkoutLoaded && state.message.isNotEmpty) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.message)));
            } else if (state is WorkoutError) {
              alertBoxMessage(context, state.message);
            }
          },
          builder: (context, state) {
            if (state is WorkoutLoading || state is WorkoutInitial) {
              return const AppShimmerList();
            }
            if (state is WorkoutError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    state.message,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.danger),
                  ),
                ),
              );
            }
            final loaded = state as WorkoutLoaded;

            return ResponsiveBody(
              child: Column(
                children: [
                  AppProcessingBar(isProcessing: loaded.isProcessing),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTodayTab(context, loaded),
                        _buildHistoryTab(context, loaded),
                        _buildRewardsTab(context, loaded),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String _levelEmoji(int levelNumber) {
    switch (levelNumber) {
      case 1:
        return '🐣';
      case 2:
        return '⚡';
      case 3:
        return '🏆';
      case 4:
        return '🌟';
      default:
        return '👑';
    }
  }

  (String, String) _todayMood(
    int totalCount,
    double progress,
    DailyWorkoutStatus status,
  ) {
    if (totalCount == 0) {
      return ('😴', 'Couch mode? Pick one quick move and wake those muscles up!');
    }
    if (status == DailyWorkoutStatus.completed || progress >= 1.0) {
      return ('🎉', 'BOOM! Workout crushed! +10 XP earned today!');
    }
    if (progress >= 0.5) {
      return ('🚀', 'Halfway beast mode! Finish strong for +10 XP!');
    }
    if (progress > 0) {
      return ('🔥', 'Warming up! Keep that momentum rolling!');
    }
    return ('⚡', 'Game on! Knock out your first exercise for +10 XP!');
  }

  // ---------------------------------------------------------------------------
  // TODAY TAB
  // ---------------------------------------------------------------------------
  Widget _buildTodayTab(BuildContext context, WorkoutLoaded state) {
    final colors = context.appColors;
    final hPad = AppResponsive.horizontalPadding(MediaQuery.sizeOf(context).width);
    final today = DateTime.now();
    final todayKey = _todayKey();
    final workout = state.todayWorkout;
    final details = workout?.details ?? const <WorkoutDetailItem>[];
    final status = workout?.status ?? DailyWorkoutStatus.notStarted;
    final totalCount = details.length;
    final completedCount = details.where((d) => d.isCompleted).length;
    final double overallProgress = details.isEmpty
        ? 0.0
        : details.fold<double>(0.0, (s, d) => s + d.progressRatio) /
            details.length;
    final mood = _todayMood(totalCount, overallProgress, status);
    final week = state.currentWeekSummary;
    final level = week.level;
    WorkoutRewardItem? nextReward;
    for (final r in state.rewards) {
      if (!r.isUnlocked(week.totalPoints)) {
        nextReward = r;
        break;
      }
    }

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () async {
        context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
        await Future.delayed(const Duration(milliseconds: 350));
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 28),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FintechCard(
            gradient: colors.heroGradient,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Today's Workout",
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('EEE, MMM dd, yyyy').format(today),
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMiniStat(
                        label: 'Exercises',
                        value: '$totalCount',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryMiniStat(
                        label: 'Completed',
                        value: '$completedCount / $totalCount',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryMiniStat(
                        label: 'Progress',
                        value: '${(overallProgress * 100).round()}%',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(mood.$1, style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        mood.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: overallProgress,
                    minHeight: 8,
                    backgroundColor: colors.border.withValues(alpha: 0.45),
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openAddExerciseSheet(
                      context,
                      state,
                      todayKey,
                    ),
                    icon: Icon(Icons.add_rounded, color: colors.onAccent),
                    label: Text(
                      'Add Exercise',
                      style: TextStyle(
                        color: colors.onAccent,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => DefaultTabController.of(context).animateTo(2),
              child: FintechCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                borderColor: colors.accent.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _levelEmoji(level.levelNumber),
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${week.totalPoints} XP • Level ${level.levelNumber} – ${level.title}',
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nextReward != null
                                ? '${nextReward.emoji} ${(nextReward.targetPoints - week.totalPoints).clamp(1, 99999)} XP to unlock "${nextReward.title}"'
                                : (state.rewards.isNotEmpty
                                    ? '🎉 All weekly rewards unlocked!'
                                    : '🎁 Tap to set your weekly rewards!'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.accent,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (details.isEmpty)
            FintechCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
              child: Column(
                children: [
                  const Text('🏋️‍♂️', style: TextStyle(fontSize: 38)),
                  const SizedBox(height: 10),
                  Text(
                    'No Sweat Yet Today!',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pick Jumping Jacks, Running, Plank, or your own move to earn +10 XP today.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          else
            ...details.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SimpleExerciseCard(
                  item: item,
                  onUpdateProgress: () =>
                      _openUpdateProgressDialog(context, item),
                  onMarkComplete: () {
                    context.read<WorkoutBloc>().add(
                          UpdateWorkoutDetailEvent(
                            detailId: item.id,
                            workoutId: item.workoutId,
                            sets: item.sets,
                            reps: item.reps,
                            weight: item.weight,
                            measurementType: item.measurementType,
                            targetValue: item.effectiveTarget,
                            completedValue: item.effectiveTarget,
                            isCompleted: true,
                            isSkipped: false,
                          ),
                        );
                  },
                  onEdit: () => _openEditTargetSheet(context, item),
                  onDelete: () async {
                    final ok = await yes_or_no_alert(
                      context,
                      'Delete Exercise',
                      'Remove ${item.exerciseName} from today\'s workout?',
                    );
                    if (ok == true && context.mounted) {
                      context.read<WorkoutBloc>().add(
                            DeleteWorkoutDetailEvent(
                              detailId: item.id,
                              workoutId: item.workoutId,
                            ),
                          );
                    }
                  },
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HISTORY TAB
  // ---------------------------------------------------------------------------
  Widget _buildHistoryTab(BuildContext context, WorkoutLoaded state) {
    final colors = context.appColors;
    final hPad = AppResponsive.horizontalPadding(MediaQuery.sizeOf(context).width);
    final workouts = state.dailyWorkouts;

    if (workouts.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(hPad),
        child: const EmptyStateCard(
          icon: Icons.history_rounded,
          title: 'No Workout History Yet',
          subtitle:
              'Exercises you add and track in Today will appear here automatically.',
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 24),
      itemCount: workouts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final w = workouts[index];
        final dt = DateTime.tryParse(w.workoutDate);
        final formattedDate = dt != null
            ? DateFormat('EEE, MMM dd, yyyy').format(dt)
            : w.workoutDate;

        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openHistoryDetailSheet(context, w, formattedDate),
          child: FintechCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formattedDate,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _StatusBadge(status: w.status),
                  ],
                ),
                const SizedBox(height: 8),
                ...w.details.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(
                          iconForExercise(d.exerciseName),
                          size: 15,
                          color: d.isCompleted
                              ? colors.accent
                              : colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            d.exerciseName,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          d.completedSummary,
                          style: TextStyle(
                            color: d.isCompleted
                                ? colors.accent
                                : colors.textSecondary,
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
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // SIMPLE 2-STEP ADD EXERCISE SHEET
  // ---------------------------------------------------------------------------
  void _openAddExerciseSheet(
    BuildContext context,
    WorkoutLoaded state,
    String targetDate,
  ) {
    final colors = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _SimpleAddExerciseSheet(
        existingCustomExercises:
            state.exercises.where((e) => e.isCustom).toList(),
        onSave: ({
          required String name,
          required String category,
          required bool isCustom,
          required ExerciseMeasurementType measurementType,
          required double targetValue,
          required int sets,
          required int reps,
          required double weight,
        }) {
          context.read<WorkoutBloc>().add(
                AddExerciseToWorkoutEvent(
                  workoutDate: targetDate,
                  exerciseName: name,
                  exerciseCategory: category,
                  isCustomExercise: isCustom,
                  measurementType: measurementType,
                  targetValue: targetValue,
                  sets: sets,
                  reps: reps,
                  weight: weight,
                ),
              );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UPDATE COMPLETED PROGRESS DIALOG
  // ---------------------------------------------------------------------------
  Future<void> _openUpdateProgressDialog(
    BuildContext context,
    WorkoutDetailItem item,
  ) async {
    final controller = TextEditingController(
      text: formatWorkoutNumber(item.completedValue),
    );
    final String unitHint = item.measurementType == ExerciseMeasurementType.setsReps
        ? 'Completed Sets (of ${item.sets})'
        : 'Completed ${item.measurementType.unitLabel} (Target: ${formatWorkoutNumber(item.effectiveTarget)})';

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final colors = dialogCtx.appColors;
        return AlertDialog(
          backgroundColor: colors.surface,
          title: Text(
            'Update ${item.exerciseName}',
            style: TextStyle(color: colors.textPrimary, fontSize: 17),
          ),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            style: TextStyle(color: colors.textPrimary, fontSize: 16),
            decoration: InputDecoration(
              labelText: unitHint,
              labelStyle: TextStyle(color: colors.textSecondary),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final val = double.tryParse(controller.text.trim());
                if (val == null || val < 0) return;
                final reached = val >= item.effectiveTarget;
                context.read<WorkoutBloc>().add(
                      UpdateWorkoutDetailEvent(
                        detailId: item.id,
                        workoutId: item.workoutId,
                        sets: item.sets,
                        reps: item.reps,
                        weight: item.weight,
                        measurementType: item.measurementType,
                        targetValue: item.effectiveTarget,
                        completedValue: val,
                        isCompleted: reached,
                        isSkipped: false,
                      ),
                    );
                Navigator.pop(dialogCtx);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // EDIT TARGET SHEET
  // ---------------------------------------------------------------------------
  void _openEditTargetSheet(BuildContext context, WorkoutDetailItem item) {
    final colors = context.appColors;
    final targetCtrl =
        TextEditingController(text: formatWorkoutNumber(item.effectiveTarget));
    final setsCtrl = TextEditingController(text: '${item.sets}');
    final repsCtrl = TextEditingController(text: '${item.reps}');
    final weightCtrl =
        TextEditingController(text: formatWorkoutNumber(item.weight));
    final isSetsReps = item.measurementType == ExerciseMeasurementType.setsReps;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(
                  title: 'Edit ${item.exerciseName}',
                  subtitle: 'Update your target',
                ),
                if (isSetsReps)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: setsCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: colors.textPrimary),
                          decoration: const InputDecoration(labelText: 'Sets'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: repsCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: colors.textPrimary),
                          decoration: const InputDecoration(labelText: 'Reps'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: TextStyle(color: colors.textPrimary),
                          decoration:
                              const InputDecoration(labelText: 'Weight (kg)'),
                        ),
                      ),
                    ],
                  )
                else
                  TextField(
                    controller: targetCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(color: colors.textPrimary, fontSize: 16),
                    decoration: InputDecoration(
                      labelText: 'Target (${item.measurementType.unitLabel})',
                    ),
                  ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () {
                    final newSets =
                        int.tryParse(setsCtrl.text.trim()) ?? item.sets;
                    final newReps =
                        int.tryParse(repsCtrl.text.trim()) ?? item.reps;
                    final newWeight =
                        double.tryParse(weightCtrl.text.trim()) ?? item.weight;
                    final newTarget = isSetsReps
                        ? newSets.toDouble()
                        : (double.tryParse(targetCtrl.text.trim()) ??
                            item.effectiveTarget);
                    context.read<WorkoutBloc>().add(
                          UpdateWorkoutDetailEvent(
                            detailId: item.id,
                            workoutId: item.workoutId,
                            sets: newSets,
                            reps: newReps,
                            weight: newWeight,
                            measurementType: item.measurementType,
                            targetValue: newTarget,
                            completedValue: item.completedValue,
                            isCompleted: item.completedValue >= newTarget,
                            isSkipped: false,
                          ),
                        );
                    Navigator.pop(sheetCtx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Save Target',
                    style: TextStyle(
                      color: colors.onAccent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // HISTORY DETAIL SHEET
  // ---------------------------------------------------------------------------
  void _openHistoryDetailSheet(
    BuildContext context,
    DailyWorkout workout,
    String formattedDate,
  ) {
    final colors = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(
                  title: formattedDate,
                  subtitle:
                      '${workout.status.label} • ${workout.completedCount}/${workout.totalCount} completed',
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: workout.details.length,
                    separatorBuilder: (_, __) => Divider(
                      color: colors.border.withValues(alpha: 0.6),
                      height: 16,
                    ),
                    itemBuilder: (_, i) {
                      final d = workout.details[i];
                      return Row(
                        children: [
                          Icon(
                            iconForExercise(d.exerciseName),
                            color: d.isCompleted
                                ? colors.accent
                                : colors.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.exerciseName,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Target: ${d.targetSummary}',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            d.completedSummary,
                            style: TextStyle(
                              color: d.isCompleted
                                  ? colors.accent
                                  : colors.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await yes_or_no_alert(
                      context,
                      'Delete Workout',
                      'Delete workout record for $formattedDate?',
                    );
                    if (ok == true && context.mounted) {
                      context
                          .read<WorkoutBloc>()
                          .add(DeleteDailyWorkoutEvent(workout.id));
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    }
                  },
                  icon: Icon(Icons.delete_outline_rounded, color: colors.danger),
                  label: Text(
                    'Delete Workout',
                    style: TextStyle(color: colors.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.border),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // REWARDS & WEEKLY PROGRESS TAB
  // ---------------------------------------------------------------------------
  Widget _buildRewardsTab(BuildContext context, WorkoutLoaded state) {
    final colors = context.appColors;
    final hPad =
        AppResponsive.horizontalPadding(MediaQuery.sizeOf(context).width);
    final week = state.currentWeekSummary;
    final level = week.level;
    final rewards = state.rewards;
    final prevWeeks = state.previousWeeks;

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () async {
        context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
        await Future.delayed(const Duration(milliseconds: 350));
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Your Weekly Progress
            FintechCard(
              gradient: colors.heroGradient,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your Weekly Progress',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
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
                          week.weekRangeLabel,
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _levelEmoji(level.levelNumber),
                          style: const TextStyle(fontSize: 28),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${week.totalPoints} XP',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            Text(
                              'Points earned this week',
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (int lvl = 1; lvl <= 5; lvl++) ...[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: level.levelNumber >= lvl
                                  ? colors.accent.withValues(alpha: 0.16)
                                  : colors.surface.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: level.levelNumber == lvl
                                    ? colors.accent
                                    : (level.levelNumber > lvl
                                        ? colors.accent.withValues(alpha: 0.4)
                                        : colors.border),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _levelEmoji(lvl),
                                  style: const TextStyle(fontSize: 15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'L$lvl',
                                  style: TextStyle(
                                    color: level.levelNumber >= lvl
                                        ? colors.accent
                                        : colors.textMuted,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (lvl < 5) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accentCyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: colors.accentCyan.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          'Level ${level.levelNumber} – ${level.title}',
                          style: TextStyle(
                            color: colors.accentCyan,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${week.completedWorkouts} workout${week.completedWorkouts == 1 ? '' : 's'}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: level.progressRatio,
                      minHeight: 8,
                      backgroundColor: colors.surfaceElevated,
                      valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    level.nextLevelHint,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Earn: +10 XP/workout • +5 two/day • +20 5-day streak${week.streakBonusAwarded ? ' ✓' : ''}',
                    style: TextStyle(
                      color: colors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. My Weekly Rewards Header + Add Reward
            Row(
              children: [
                Expanded(
                  child: Text(
                    'My Weekly Rewards',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openRewardSheet(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Add Reward',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (rewards.isEmpty)
              const EmptyStateCard(
                icon: Icons.card_giftcard_rounded,
                title: 'No Personal Rewards Yet',
                subtitle:
                    'Tap Add Reward to set a fun goal for your weekly points.',
              )
            else
              for (final reward in rewards) ...[
                _buildRewardCard(
                  context: context,
                  reward: reward,
                  weeklyPoints: week.totalPoints,
                ),
                const SizedBox(height: 10),
              ],

            const SizedBox(height: 18),

            // 3. Previous Week History
            Text(
              'Previous Week History',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (prevWeeks.isEmpty)
              FintechCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      color: colors.textMuted,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your past weekly XP, levels, and unlocked rewards will appear here next week.',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final past in prevWeeks) ...[
                _buildPreviousWeekCard(
                  context: context,
                  summary: past,
                  rewards: rewards,
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildRewardCard({
    required BuildContext context,
    required WorkoutRewardItem reward,
    required int weeklyPoints,
  }) {
    final colors = context.appColors;
    final unlocked = reward.isUnlocked(weeklyPoints);
    final inProgress = !unlocked && weeklyPoints > 0;
    final ratio = reward.progressRatio(weeklyPoints);

    final Color statusColor = unlocked
        ? colors.accent
        : (inProgress ? colors.accentCyan : colors.textMuted);
    final String statusText = unlocked
        ? '🎉 Unlocked'
        : (inProgress
            ? '$weeklyPoints / ${reward.targetPoints}'
            : '🔒 Locked');
    final int remainingPts = (reward.targetPoints - weeklyPoints).clamp(0, 99999);
    final String targetHint = unlocked
        ? 'Target: ${reward.targetPoints} XP • Treat yourself!'
        : (inProgress
            ? 'Target: ${reward.targetPoints} XP • 🔥 $remainingPts XP to go'
            : 'Target: ${reward.targetPoints} XP');

    return FintechCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: unlocked
          ? Color.alphaBlend(
              colors.accent.withValues(alpha: 0.08),
              colors.surface,
            )
          : null,
      borderColor: unlocked ? colors.accent.withValues(alpha: 0.55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  reward.emoji,
                  style: const TextStyle(fontSize: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  reward.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  targetHint,
                  style: TextStyle(
                    color: unlocked ? colors.accent : colors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onPressed: () => _openRewardSheet(context, existing: reward),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: colors.danger,
                ),
                onPressed: () async {
                  final ok = await yes_or_no_alert(
                    context,
                    'Delete Reward',
                    'Remove "${reward.title}" from your rewards?',
                  );
                  if (ok == true && context.mounted) {
                    context
                        .read<WorkoutBloc>()
                        .add(DeleteWorkoutRewardEvent(reward.id));
                  }
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: colors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviousWeekCard({
    required BuildContext context,
    required WeeklyPointsSummary summary,
    required List<WorkoutRewardItem> rewards,
  }) {
    final colors = context.appColors;
    final unlockedCount =
        rewards.where((r) => r.isUnlocked(summary.totalPoints)).length;

    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'L${summary.level.levelNumber}',
              style: TextStyle(
                color: colors.accent,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.weekRangeLabel,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Level ${summary.level.levelNumber} – ${summary.level.title} • ${summary.completedWorkouts} workouts • $unlockedCount unlocked',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${summary.totalPoints} XP',
            style: TextStyle(
              color: colors.accent,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openRewardSheet(
    BuildContext context, {
    WorkoutRewardItem? existing,
  }) async {
    final colors = context.appColors;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final pointsCtrl = TextEditingController(
      text: existing != null ? existing.targetPoints.toString() : '100',
    );
    String selectedEmoji = existing?.emoji ?? kRewardEmojiPresets.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SheetHeader(
                      title: existing == null ? 'Add Reward' : 'Edit Reward',
                      subtitle:
                          'Set a personal reward you want to unlock this week',
                    ),
                    Text(
                      'Choose Icon',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final emoji in kRewardEmojiPresets)
                          GestureDetector(
                            onTap: () =>
                                setSheetState(() => selectedEmoji = emoji),
                            child: Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selectedEmoji == emoji
                                    ? colors.accent.withValues(alpha: 0.18)
                                    : colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selectedEmoji == emoji
                                      ? colors.accent
                                      : colors.border,
                                ),
                              ),
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: titleCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Reward Title',
                        hintText: 'e.g. Eat my favourite food',
                        labelStyle: TextStyle(color: colors.textSecondary),
                        filled: true,
                        fillColor: colors.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: colors.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pointsCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Target Points (XP)',
                        hintText: 'e.g. 100',
                        labelStyle: TextStyle(color: colors.textSecondary),
                        filled: true,
                        fillColor: colors.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: colors.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: () {
                        final title = titleCtrl.text.trim();
                        final pts = int.tryParse(pointsCtrl.text.trim()) ?? 0;
                        if (title.isEmpty || pts <= 0) {
                          alertBoxMessage(
                            context,
                            'Please enter a reward title and positive target points.',
                          );
                          return;
                        }
                        if (existing == null) {
                          context.read<WorkoutBloc>().add(
                                AddWorkoutRewardEvent(
                                  title: title,
                                  emoji: selectedEmoji,
                                  targetPoints: pts,
                                ),
                              );
                        } else {
                          context.read<WorkoutBloc>().add(
                                UpdateWorkoutRewardEvent(
                                  id: existing.id,
                                  title: title,
                                  emoji: selectedEmoji,
                                  targetPoints: pts,
                                ),
                              );
                        }
                        Navigator.pop(sheetCtx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Save Reward',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// SIMPLE 2-STEP ADD EXERCISE SHEET WIDGET
// -----------------------------------------------------------------------------
typedef _SaveExerciseCallback = void Function({
  required String name,
  required String category,
  required bool isCustom,
  required ExerciseMeasurementType measurementType,
  required double targetValue,
  required int sets,
  required int reps,
  required double weight,
});

class _SimpleAddExerciseSheet extends StatefulWidget {
  final List<ExerciseItem> existingCustomExercises;
  final _SaveExerciseCallback onSave;

  const _SimpleAddExerciseSheet({
    required this.existingCustomExercises,
    required this.onSave,
  });

  @override
  State<_SimpleAddExerciseSheet> createState() =>
      _SimpleAddExerciseSheetState();
}

class _SimpleAddExerciseSheetState extends State<_SimpleAddExerciseSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customNameController = TextEditingController();
  final TextEditingController _targetController = TextEditingController();
  final TextEditingController _setsController = TextEditingController(text: '3');
  final TextEditingController _repsController = TextEditingController(text: '12');
  final TextEditingController _weightController =
      TextEditingController(text: '10');

  String? _selectedName;
  String _selectedCategory = 'Other';
  bool _isCustomMode = false;
  List<ExerciseMeasurementType> _allowedTypes = [ExerciseMeasurementType.reps];
  ExerciseMeasurementType _selectedType = ExerciseMeasurementType.reps;

  @override
  void dispose() {
    _searchController.dispose();
    _customNameController.dispose();
    _targetController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _selectPreset(ExercisePresetSpec preset) {
    setState(() {
      _selectedName = preset.name;
      _selectedCategory = preset.defaultCategory;
      _isCustomMode = false;
      _allowedTypes = preset.allowedMeasurements;
      _selectedType = preset.allowedMeasurements.first;
      _targetController.text = formatWorkoutNumber(preset.defaultTarget);
    });
  }

  void _selectSavedCustom(ExerciseItem item) {
    setState(() {
      _selectedName = item.name;
      _selectedCategory = item.category;
      _isCustomMode = false;
      _allowedTypes = ExerciseMeasurementType.values;
      _selectedType = ExerciseMeasurementType.reps;
      _targetController.text = '20';
    });
  }

  void _selectCustomMode() {
    setState(() {
      _selectedName = 'Custom Exercise';
      _selectedCategory = 'Other';
      _isCustomMode = true;
      _allowedTypes = ExerciseMeasurementType.values;
      _selectedType = ExerciseMeasurementType.reps;
      _targetController.text = '20';
    });
  }

  void _submit() {
    final name = _isCustomMode
        ? _customNameController.text.trim()
        : (_selectedName ?? '').trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an exercise name')),
      );
      return;
    }

    final sets = int.tryParse(_setsController.text.trim()) ?? 3;
    final reps = int.tryParse(_repsController.text.trim()) ?? 10;
    final weight = double.tryParse(_weightController.text.trim()) ?? 0.0;
    final targetVal = _selectedType == ExerciseMeasurementType.setsReps
        ? sets.toDouble()
        : (double.tryParse(_targetController.text.trim()) ?? 0.0);

    if (targetVal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid target')),
      );
      return;
    }

    widget.onSave(
      name: name,
      category: _selectedCategory,
      isCustom: _isCustomMode,
      measurementType: _selectedType,
      targetValue: targetVal,
      sets: sets,
      reps: reps,
      weight: weight,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final query = _searchController.text.trim().toLowerCase();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: _selectedName == null
            ? _buildStep1Select(colors, query)
            : _buildStep2Target(colors),
      ),
    );
  }

  Widget _buildStep1Select(AppThemeColors colors, String query) {
    final presets = kSimpleExercisePresets
        .where((p) => query.isEmpty || p.name.toLowerCase().contains(query))
        .toList();
    final customs = widget.existingCustomExercises
        .where((c) => query.isEmpty || c.name.toLowerCase().contains(query))
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(
          title: 'Select Exercise',
          subtitle: 'Choose an exercise to add to today\'s workout',
        ),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          style: TextStyle(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Search exercise...',
            hintStyle: TextStyle(color: colors.textMuted),
            prefixIcon: Icon(Icons.search_rounded, color: colors.textSecondary),
            filled: true,
            fillColor: colors.background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: colors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: colors.border),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 330),
          child: ListView(
            shrinkWrap: true,
            children: [
              ...presets.map(
                (p) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.accent.withValues(alpha: 0.14),
                    child: Icon(p.icon, color: colors.accent, size: 20),
                  ),
                  title: Text(
                    p.name,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
                  ),
                  onTap: () => _selectPreset(p),
                ),
              ),
              ...customs.map(
                (c) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.accentCyan.withValues(alpha: 0.14),
                    child: Icon(
                      Icons.fitness_center_rounded,
                      color: colors.accentCyan,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    c.name,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Custom',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
                  ),
                  onTap: () => _selectSavedCustom(c),
                ),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colors.warning.withValues(alpha: 0.16),
                  child: Icon(Icons.add_rounded, color: colors.warning),
                ),
                title: Text(
                  'Custom Exercise',
                  style: TextStyle(
                    color: colors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Add your own exercise name & target',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colors.warning,
                ),
                onTap: _selectCustomMode,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Target(AppThemeColors colors) {
    final isSetsReps = _selectedType == ExerciseMeasurementType.setsReps;
    final String fieldLabel;
    if (_selectedName?.toLowerCase() == 'skipping' &&
        _selectedType == ExerciseMeasurementType.reps) {
      fieldLabel = 'Number of jumps';
    } else {
      fieldLabel = 'Target ${_selectedType.displayLabel}';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _selectedName = null),
              icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            ),
            Expanded(
              child: Text(
                _isCustomMode ? 'Custom Exercise' : _selectedName!,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_isCustomMode) ...[
          TextField(
            controller: _customNameController,
            autofocus: true,
            style: TextStyle(color: colors.textPrimary, fontSize: 16),
            decoration: const InputDecoration(
              labelText: 'Exercise Name',
              hintText: 'e.g., Burpees',
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_allowedTypes.length > 1) ...[
          Text(
            'Measurement',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _allowedTypes.map((t) {
              final selected = _selectedType == t;
              final chipLabel =
                  (_selectedName?.toLowerCase() == 'skipping' &&
                          t == ExerciseMeasurementType.reps)
                      ? 'Jumps'
                      : t.displayLabel;
              return ChoiceChip(
                showCheckmark: false,
                label: Text(chipLabel),
                selected: selected,
                selectedColor: colors.accent.withValues(alpha: 0.18),
                labelStyle: TextStyle(
                  color: selected ? colors.accent : colors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _selectedType = t),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
        ],
        if (isSetsReps)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _setsController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: colors.textPrimary, fontSize: 16),
                  decoration: const InputDecoration(labelText: 'Sets'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _repsController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: colors.textPrimary, fontSize: 16),
                  decoration: const InputDecoration(labelText: 'Reps'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _weightController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(color: colors.textPrimary, fontSize: 16),
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                ),
              ),
            ],
          )
        else
          TextField(
            controller: _targetController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: !_isCustomMode,
            style: TextStyle(color: colors.textPrimary, fontSize: 18),
            decoration: InputDecoration(labelText: fieldLabel),
          ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.accent,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            'Save Exercise',
            style: TextStyle(
              color: colors.onAccent,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// SIMPLE REUSABLE WIDGETS
// -----------------------------------------------------------------------------
class _SimpleExerciseCard extends StatelessWidget {
  final WorkoutDetailItem item;
  final VoidCallback onUpdateProgress;
  final VoidCallback onMarkComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SimpleExerciseCard({
    required this.item,
    required this.onUpdateProgress,
    required this.onMarkComplete,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final progress = item.progressRatio;

    return FintechCard(
      padding: const EdgeInsets.all(14),
      borderColor: item.isCompleted
          ? colors.accent.withValues(alpha: 0.45)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: (item.isCompleted
                        ? colors.accent
                        : colors.accentCyan)
                    .withValues(alpha: 0.14),
                child: Icon(
                  iconForExercise(item.exerciseName),
                  color: item.isCompleted ? colors.accent : colors.accentCyan,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.exerciseName,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Target: ${item.targetSummary}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      'Completed: ${item.completedSummary}',
                      style: TextStyle(
                        color: item.isCompleted
                            ? colors.accent
                            : colors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: onEdit,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: colors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: colors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: colors.border.withValues(alpha: 0.45),
              valueColor: AlwaysStoppedAnimation<Color>(
                item.isCompleted ? colors.accent : colors.accentCyan,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onUpdateProgress,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Update Progress',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (!item.isCompleted) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onMarkComplete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Mark Complete',
                      style: TextStyle(
                        color: colors.onAccent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryMiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final DailyWorkoutStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final Color color;
    switch (status) {
      case DailyWorkoutStatus.completed:
        color = colors.accent;
        break;
      case DailyWorkoutStatus.partial:
        color = colors.warning;
        break;
      case DailyWorkoutStatus.unfinished:
        color = colors.accentCyan;
        break;
      case DailyWorkoutStatus.notStarted:
        color = colors.textSecondary;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
        child: Text(
          status.label,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
  }
}

class _PointsRuleChip extends StatelessWidget {
  final String label;
  final bool highlighted;

  const _PointsRuleChip({
    required this.label,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? colors.accent.withValues(alpha: 0.16)
            : colors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? colors.accent.withValues(alpha: 0.5)
              : colors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: highlighted ? colors.accent : colors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
