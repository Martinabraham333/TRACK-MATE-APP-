import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/SCREENS/workout_analytics_page.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();

  final TextEditingController _sessionDurationController =
      TextEditingController();
  final TextEditingController _sessionCountController = TextEditingController();
  final TextEditingController _sessionNotesController = TextEditingController();

  static const List<String> _workoutTypes = [
    'Strength',
    'Cardio',
    'HIIT',
    'Yoga',
    'Flexibility',
    'Sports',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _durationController.dispose();
    _sessionDurationController.dispose();
    _sessionCountController.dispose();
    _sessionNotesController.dispose();
    super.dispose();
  }

  IconData _iconForType(String type) {
    switch (type.toLowerCase()) {
      case 'strength':
        return Icons.fitness_center_rounded;
      case 'cardio':
        return Icons.directions_run_rounded;
      case 'hiit':
        return Icons.flash_on_rounded;
      case 'yoga':
        return Icons.self_improvement_rounded;
      case 'flexibility':
        return Icons.accessibility_new_rounded;
      case 'sports':
        return Icons.sports_basketball_rounded;
      default:
        return Icons.sports_gymnastics_rounded;
    }
  }

  void _openWorkoutFormSheet({WorkoutModel? existing}) {
    final bool isEdit = existing != null;
    _nameController.text = isEdit ? existing.name : '';
    _descController.text = isEdit ? existing.description : '';
    _durationController.text =
        isEdit && existing.targetDuration != null
            ? existing.targetDuration.toString()
            : '';
    String selectedType = isEdit ? existing.type : _workoutTypes.first;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      builder: (sheetContext) {
        final colors = sheetContext.appColors;
        final width = MediaQuery.of(sheetContext).size.width;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SheetHeader(
                    title: isEdit ? "Edit Workout" : "New Workout",
                    subtitle: "Define a workout for your daily tracking list",
                  ),
                  CustomTextField(
                    controller: _nameController,
                    hintText: "Workout Name (e.g., Push-ups, Running)",
                    widthSize: double.infinity,
                    icon: Icons.fitness_center_rounded,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _descController,
                    hintText: "Description (Optional)",
                    widthSize: double.infinity,
                    minLines: 2,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Workout Type",
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _workoutTypes.map((type) {
                      final selected = type == selectedType;
                      return ChoiceChip(
                        label: Text(type),
                        selected: selected,
                        selectedColor: colors.accent.withValues(alpha: 0.2),
                        backgroundColor: colors.surfaceElevated,
                        labelStyle: TextStyle(
                          color: selected ? colors.accent : colors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        side: BorderSide(
                          color: selected ? colors.accent : colors.border,
                        ),
                        onSelected: (_) =>
                            setSheetState(() => selectedType = type),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _durationController,
                    hintText: "Target Duration in minutes (Optional)",
                    widthSize: double.infinity,
                    keyboardType: TextInputType.number,
                    icon: Icons.timer_outlined,
                  ),
                  const SizedBox(height: 22),
                  CustomButton(
                    title: isEdit ? "Update Workout" : "Save Workout",
                    width: width,
                    ontap: () {
                      final name = _nameController.text.trim();
                      if (name.isEmpty) {
                        alertBoxMessage(
                            sheetContext, 'Please enter a workout name.');
                        return;
                      }
                      final durRaw = _durationController.text.trim();
                      int? targetDur;
                      if (durRaw.isNotEmpty) {
                        targetDur = int.tryParse(durRaw);
                        if (targetDur == null || targetDur <= 0) {
                          alertBoxMessage(
                              sheetContext, 'Target duration must be > 0.');
                          return;
                        }
                      }
                      if (isEdit) {
                        context.read<WorkoutBloc>().add(
                              UpdateWorkoutEvent(
                                id: existing.id,
                                name: name,
                                description: _descController.text.trim(),
                                type: selectedType,
                                targetDuration: targetDur,
                              ),
                            );
                      } else {
                        context.read<WorkoutBloc>().add(
                              AddWorkoutEvent(
                                name: name,
                                description: _descController.text.trim(),
                                type: selectedType,
                                targetDuration: targetDur,
                              ),
                            );
                      }
                      Navigator.pop(sheetContext);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openLogSessionSheet({
    required WorkoutModel workout,
    required DateTime selectedDate,
    WorkoutLogModel? existingLog,
  }) {
    final bool isEdit = existingLog != null;
    _sessionDurationController.text = isEdit
        ? existingLog.durationMinutes.toString()
        : (workout.targetDuration?.toString() ?? '30');
    _sessionCountController.text =
        isEdit ? existingLog.sessionsCount.toString() : '1';
    _sessionNotesController.text = isEdit ? existingLog.notes : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      builder: (sheetContext) {
        final width = MediaQuery.of(sheetContext).size.width;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(
                title: isEdit
                    ? "Edit Session • ${workout.name}"
                    : "Log Session • ${workout.name}",
                subtitle: DateFormat('EEEE, MMM dd, yyyy').format(selectedDate),
              ),
              CustomTextField(
                controller: _sessionCountController,
                hintText: "Sessions / Sets Count (e.g., 1)",
                widthSize: double.infinity,
                keyboardType: TextInputType.number,
                icon: Icons.repeat_rounded,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: _sessionDurationController,
                hintText: "Duration in minutes (e.g., 30)",
                widthSize: double.infinity,
                keyboardType: TextInputType.number,
                icon: Icons.timer_outlined,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: _sessionNotesController,
                hintText: "Notes (Optional)",
                widthSize: double.infinity,
                minLines: 2,
                maxLines: 3,
              ),
              const SizedBox(height: 22),
              CustomButton(
                title: isEdit ? "Update Session" : "Record Session",
                width: width,
                ontap: () {
                  final count = int.tryParse(_sessionCountController.text.trim());
                  final dur =
                      int.tryParse(_sessionDurationController.text.trim());
                  if (count == null || count <= 0) {
                    alertBoxMessage(
                        sheetContext, 'Enter a valid session count (> 0).');
                    return;
                  }
                  if (dur == null || dur < 0) {
                    alertBoxMessage(
                        sheetContext, 'Enter a valid duration (>= 0).');
                    return;
                  }
                  if (isEdit) {
                    context.read<WorkoutBloc>().add(
                          UpdateWorkoutLogEvent(
                            logId: existingLog.logId,
                            durationMinutes: dur,
                            sessionsCount: count,
                            notes: _sessionNotesController.text.trim(),
                          ),
                        );
                  } else {
                    context.read<WorkoutBloc>().add(
                          LogWorkoutSessionEvent(
                            workoutId: workout.id,
                            date: WorkoutAnalytics.formatKey(selectedDate),
                            durationMinutes: dur,
                            sessionsCount: count,
                            notes: _sessionNotesController.text.trim(),
                          ),
                        );
                  }
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickDate(DateTime current) async {
    final colors = context.appColors;
    final baseTheme = Theme.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: colors.accent,
              onPrimary: colors.onAccent,
              surface: colors.surface,
              onSurface: colors.textPrimary,
            ),
            dialogTheme: DialogThemeData(backgroundColor: colors.surface),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      context.read<WorkoutBloc>().add(SelectWorkoutDateEvent(picked));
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
          "Workout Tracker",
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: "Workout Analytics",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WorkoutAnalyticsPage(),
                ),
              );
            },
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.bar_chart_rounded,
                color: colors.accent,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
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
              title: "Workout Error",
              subtitle: state.message,
            );
          }
          final loaded = state as WorkoutLoaded;
          final selectedDate = loaded.selectedDate;
          final selectedKey = WorkoutAnalytics.formatKey(selectedDate);
          final today = WorkoutAnalytics.dateOnly(DateTime.now());
          final bool isFuture = selectedDate.isAfter(today);
          final DayWorkoutStatus dayStatus = isFuture
              ? DayWorkoutStatus.upcoming
              : (loaded.analytics.dayStatusMap[selectedKey] ??
                  DayWorkoutStatus.missed);

          final int daySessions = loaded.selectedDateLogs
              .fold<int>(0, (s, l) => s + l.sessionsCount);
          final int dayDuration = loaded.selectedDateLogs
              .fold<int>(0, (s, l) => s + l.durationMinutes);

          final (String statusLabel, Color statusColor) = switch (dayStatus) {
            DayWorkoutStatus.completed => ("Completed", colors.accent),
            DayWorkoutStatus.partial => ("Partial", colors.warning),
            DayWorkoutStatus.missed => ("Missed", colors.danger),
            DayWorkoutStatus.upcoming => ("Upcoming", colors.accentCyan),
          };

          return ResponsiveBody(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(width * 0.04, 8, width * 0.04, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date Navigation Bar
                FintechCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          context.read<WorkoutBloc>().add(
                                SelectWorkoutDateEvent(
                                  selectedDate.subtract(const Duration(days: 1)),
                                ),
                              );
                        },
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: colors.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickDate(selectedDate),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 15,
                                color: colors.accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                selectedKey == WorkoutAnalytics.formatKey(today)
                                    ? "Today • ${DateFormat('MMM dd').format(selectedDate)}"
                                    : DateFormat('EEE, MMM dd yyyy')
                                        .format(selectedDate),
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          context.read<WorkoutBloc>().add(
                                SelectWorkoutDateEvent(
                                  selectedDate.add(const Duration(days: 1)),
                                ),
                              );
                        },
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Daily Summary Card
                FintechCard(
                  gradient: colors.heroGradient,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "Daily Summary",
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
                              color: statusColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _DailyStat(
                              label: "Sessions",
                              value: "$daySessions",
                              color: colors.accent,
                            ),
                          ),
                          Expanded(
                            child: _DailyStat(
                              label: "Duration",
                              value: "$dayDuration min",
                              color: colors.accentCyan,
                            ),
                          ),
                          Expanded(
                            child: _DailyStat(
                              label: "Streak",
                              value: "${loaded.analytics.currentStreak}d",
                              color: colors.warning,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // My Workouts Checklist
                Row(
                  children: [
                    Text(
                      "My Workouts",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      "${loaded.workouts.length} routines",
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (loaded.workouts.isEmpty)
                  const EmptyStateCard(
                    icon: Icons.fitness_center_rounded,
                    title: "No Workouts Yet",
                    subtitle:
                        "Tap Add Workout below to create your daily workout routines.",
                  )
                else
                  for (final w in loaded.workouts) ...[
                    _buildWorkoutCard(
                      context,
                      workout: w,
                      logs: loaded.selectedDateLogs
                          .where((l) => l.workoutId == w.id)
                          .toList(),
                      selectedDate: selectedDate,
                      isFuture: isFuture,
                    ),
                    const SizedBox(height: 10),
                  ],

                if (loaded.selectedDateLogs.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    "Recorded Sessions",
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final log in loaded.selectedDateLogs) ...[
                    _buildSessionLogCard(context, log, loaded.workouts),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          "Add Workout",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => _openWorkoutFormSheet(),
      ),
    );
  }

  Widget _buildWorkoutCard(
    BuildContext context, {
    required WorkoutModel workout,
    required List<WorkoutLogModel> logs,
    required DateTime selectedDate,
    required bool isFuture,
  }) {
    final colors = context.appColors;
    final sessionsToday = logs.fold<int>(0, (s, l) => s + l.sessionsCount);
    final minutesToday = logs.fold<int>(0, (s, l) => s + l.durationMinutes);
    final bool done = sessionsToday > 0;

    return FintechCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (done ? colors.accent : colors.accentSecondary)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _iconForType(workout.type),
                  color: done ? colors.accent : colors.accentSecondary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workout.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workout.targetDuration != null
                          ? "${workout.type} • Target ${workout.targetDuration} min"
                          : workout.type,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isFuture)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent.withValues(alpha: 0.16),
                    foregroundColor: colors.accent,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _openLogSessionSheet(
                    workout: workout,
                    selectedDate: selectedDate,
                  ),
                  icon: Icon(
                    done ? Icons.add_rounded : Icons.check_rounded,
                    size: 16,
                  ),
                  label: Text(
                    done ? "Log" : "Done",
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
                color: colors.surface,
                onSelected: (value) async {
                  if (value == 'edit') {
                    _openWorkoutFormSheet(existing: workout);
                  } else if (value == 'delete') {
                    final confirm = await yes_or_no_alert(
                      context,
                      "Delete Workout",
                      "Delete '${workout.name}' and its recorded sessions?",
                    );
                    if (confirm == true && context.mounted) {
                      context
                          .read<WorkoutBloc>()
                          .add(DeleteWorkoutEvent(workout.id));
                    }
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text("Edit")),
                  const PopupMenuItem(value: 'delete', child: Text("Delete")),
                ],
              ),
            ],
          ),
          if (workout.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              workout.description,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ],
          if (done) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "Completed: $sessionsToday session(s) • $minutesToday min",
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSessionLogCard(
    BuildContext context,
    WorkoutLogModel log,
    List<WorkoutModel> workouts,
  ) {
    final colors = context.appColors;
    final parsedTime = DateTime.tryParse(log.completedAt);
    final timeLabel = parsedTime != null
        ? DateFormat('hh:mm a').format(parsedTime)
        : log.completedAt;
    final matchingWorkout = workouts.firstWhere(
      (w) => w.id == log.workoutId,
      orElse: () => WorkoutModel(
        id: log.workoutId,
        name: log.workoutName,
        description: '',
        type: log.workoutType,
        targetDuration: log.durationMinutes,
        createdAt: '',
      ),
    );

    return FintechCard(
      padding: const EdgeInsets.all(13),
      borderRadius: 16,
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: colors.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${log.workoutName} • ${log.sessionsCount}x (${log.durationMinutes} min)",
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  log.notes.isNotEmpty
                      ? "$timeLabel • ${log.notes}"
                      : "Recorded at $timeLabel",
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _openLogSessionSheet(
              workout: matchingWorkout,
              selectedDate: DateTime.tryParse(log.date) ?? DateTime.now(),
              existingLog: log,
            ),
            icon: Icon(
              Icons.edit_outlined,
              color: colors.accentCyan,
              size: 18,
            ),
          ),
          IconButton(
            onPressed: () async {
              final confirm = await yes_or_no_alert(
                context,
                "Remove Session",
                "Remove this recorded workout session?",
              );
              if (confirm == true && context.mounted) {
                context
                    .read<WorkoutBloc>()
                    .add(DeleteWorkoutLogEvent(log.logId));
              }
            },
            icon: Icon(
              Icons.delete_outline_rounded,
              color: colors.danger,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _DailyStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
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
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
