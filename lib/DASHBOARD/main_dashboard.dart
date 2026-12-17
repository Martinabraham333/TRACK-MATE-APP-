import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/DIARY/SCREENS/diary_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/expense_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/home_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTES/SCREENS/note_editor_page.dart';
import 'package:track_mate/NOTES/SCREENS/notes_page.dart';
import 'package:track_mate/NOTIFICATIONS/SCREENS/notification_settings_page.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';
import 'package:track_mate/PROFILE/WIDGETS/profile_avatar.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminder_editor_page.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminders_page.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/SCREENS/workout_page.dart';

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard>
    with WidgetsBindingObserver {
  double _todayExpense = 0.0;
  bool _hasTodayDiary = false;
  bool _diaryLoaded = false;
  Timer? _clockRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshSummaries();
    _setupNotifications();
    _clockRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshSummaries();
      _syncReminders();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      LocalAutoBackupService.instance.flushPendingBackup();
    }
  }

  Future<void> _setupNotifications() async {
    await NotificationService.instance.requestPermissions();
    await _syncReminders();
    NotificationService.instance.consumePendingLaunchNavigation();
  }

  Future<void> _syncReminders() async {
    if (!mounted) return;
    final reminderRepo = context.read<ReminderRepository>();
    await NotificationService.instance.syncAllReminders(
      expenseRepo: context.read<ExpenseRepository>(),
      workoutRepo: context.read<WorkoutRepository>(),
      diaryRepo: context.read<DiaryRepository>(),
      noteRepo: context.read<NoteRepository>(),
    );
    try {
      final reminders = await reminderRepo.fetchReminders();
      await NotificationService.instance.syncPersonalReminders(reminders);
    } catch (_) {}
  }

  Future<void> _refreshSummaries() async {
    final now = DateTime.now();
    final todayExpenseFormat = DateFormat('MMM dd yyyy').format(now);
    final todayIso = DateFormat('yyyy-MM-dd').format(now);

    if (mounted) {
      context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
      context.read<NoteBloc>().add(const LoadNotesEvent());
      context.read<ReminderBloc>().add(const LoadRemindersEvent());
      context.read<ExpenseBloc>().add(
            ExpenseEvent.fetchExpense(
              DateFormat('MMM').format(now),
              DateFormat('yyyy').format(now),
              todayExpenseFormat,
              false,
            ),
          );
    }

    final diaryRepo = context.read<DiaryRepository>();
    final diaryWritten = await diaryRepo.hasEntryForDate(todayIso);

    if (mounted) {
      setState(() {
        _hasTodayDiary = diaryWritten;
        _diaryLoaded = true;
      });
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good Morning";
    if (hour < 17) return "Good Afternoon";
    return "Good Evening";
  }

  Future<void> _navigateTo(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    await _refreshSummaries();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final profile =
        ProfileProvider.maybeOf(context)?.profile ?? const UserProfile();
    final size = MediaQuery.sizeOf(context);
    final hPad = AppResponsive.horizontalPadding(size.width);
    final now = DateTime.now();
    final todayKey = WorkoutAnalytics.formatKey(now);
    final bool isExpenseLoaded = context.watch<ExpenseBloc>().state.maybeWhen(
          loaded: (_, __, ___, ____, _____, ______, _______, ________,
                  _________) =>
              true,
          orElse: () => false,
        );

    return Scaffold(
      backgroundColor: colors.background,
      drawer: const DrawerWidget(),
      body: BlocListener<ExpenseBloc, ExpenseState>(
        listener: (context, state) {
          state.whenOrNull(
            loaded: (_, __, ___, dayExpense, ____, _____, ______, _______,
                ________) {
              final nextTotal = (dayExpense as num?)?.toDouble() ?? 0.0;
              if (mounted && nextTotal != _todayExpense) {
                setState(() {
                  _todayExpense = nextTotal;
                });
              }
            },
          );
        },
        child: Builder(
        builder: (context) {
          return SafeArea(
            child: ResponsiveBody(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool compactHeight = constraints.maxHeight < 640;
                  final content = Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Compact Header Bar
                        Row(
                          children: [
                            Material(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => Scaffold.of(context).openDrawer(),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Icon(
                                    Icons.menu_rounded,
                                    color: colors.textPrimary,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                "Thaalam Life Tracker",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            Material(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => _navigateTo(
                                  const NotificationSettingsPage(),
                                ),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Icon(
                                    Icons.notifications_none_rounded,
                                    color: colors.textPrimary,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ProfileAvatar(
                              profile: profile,
                              size: 36,
                              onTap: () => _navigateTo(const ProfilePage()),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Greeting & Current Date Section
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${_greeting()}, ${profile.greetingName}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 18.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormat('EEE, MMM dd, yyyy').format(now),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Compact Today's Snapshot
                        BlocBuilder<WorkoutBloc, WorkoutState>(
                          builder: (context, workoutState) {
                            int todaySessions = 0;
                            final bool isWorkoutLoaded =
                                workoutState is WorkoutLoaded;
                            String workoutLabel = "";
                            Color workoutColor = colors.warning;

                            if (workoutState is WorkoutLoaded) {
                              final dailyToday = workoutState.todayWorkout;
                              if (dailyToday != null &&
                                  dailyToday.details.isNotEmpty) {
                                switch (dailyToday.status) {
                                  case DailyWorkoutStatus.completed:
                                    workoutLabel =
                                        "Done (${dailyToday.completedCount}/${dailyToday.totalCount})";
                                    workoutColor = colors.accent;
                                    break;
                                  case DailyWorkoutStatus.partial:
                                    workoutLabel =
                                        "Partial (${dailyToday.completedCount}/${dailyToday.totalCount})";
                                    workoutColor = colors.warning;
                                    break;
                                  case DailyWorkoutStatus.unfinished:
                                  case DailyWorkoutStatus.notStarted:
                                    workoutLabel =
                                        "Planned (${dailyToday.totalCount})";
                                    workoutColor = colors.accentCyan;
                                    break;
                                }
                              } else {
                                final todayLogs = workoutState.allLogs
                                    .where((l) => l.date == todayKey)
                                    .toList();
                                todaySessions = todayLogs.fold<int>(
                                    0, (s, l) => s + l.sessionsCount);
                                final status = workoutState
                                    .analytics.dayStatusMap[todayKey];
                                if (todaySessions > 0) {
                                  workoutLabel =
                                      status == DayWorkoutStatus.completed
                                          ? "Done ($todaySessions)"
                                          : "Partial ($todaySessions)";
                                  workoutColor =
                                      status == DayWorkoutStatus.completed
                                          ? colors.accent
                                          : colors.warning;
                                } else {
                                  workoutLabel = "Not Started";
                                  workoutColor = colors.textSecondary;
                                }
                              }
                            }

                            return FintechCard(
                              gradient: colors.heroGradient,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              borderRadius: 15,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Today's Snapshot",
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _SnapshotPill(
                                          icon: Icons.payments_outlined,
                                          label: "Expenses",
                                          value:
                                              "₹${_todayExpense.toStringAsFixed(0)}",
                                          color: colors.accentCyan,
                                          isLoading: !isExpenseLoaded,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _SnapshotPill(
                                          icon: Icons.fitness_center_rounded,
                                          label: "Workout",
                                          value: workoutLabel,
                                          color: workoutColor,
                                          isLoading: !isWorkoutLoaded,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _SnapshotPill(
                                          icon: Icons.lock_outline_rounded,
                                          label: "Diary",
                                          value: _hasTodayDiary
                                              ? "Written"
                                              : "Pending",
                                          color: _hasTodayDiary
                                              ? colors.accent
                                              : colors.textSecondary,
                                          isLoading: !_diaryLoaded,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        Text(
                          "Your Trackers",
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Compact 2x2 Grid + 5th Reminders Card
                        if (compactHeight)
                          _buildGrid(colors, fixedHeight: 122)
                        else
                          _buildGrid(
                            colors,
                            fixedHeight: AppResponsive.isTablet(size.width)
                                ? 148
                                : ((constraints.maxHeight - 430) / 2)
                                    .clamp(118.0, 134.0),
                          ),
                        const SizedBox(height: 12),
                        _buildRemindersBannerCard(
                          colors,
                          minHeight:
                              AppResponsive.isTablet(size.width) ? 116 : 104,
                        ),
                      ],
                    ),
                  );

                  return RefreshIndicator(
                    color: colors.accent,
                    onRefresh: _refreshSummaries,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: content,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildGrid(AppThemeColors colors, {double? fixedHeight}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final expenseColor =
        isDark ? const Color(0xFF34D399) : const Color(0xFF10B981); // Green
    final workoutColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB); // Blue
    final diaryColor =
        isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED); // Purple
    final notesColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706); // Amber

    final row1 = Row(
      children: [
        Expanded(
          child: BlocBuilder<ExpenseBloc, ExpenseState>(
            builder: (context, expState) {
              final bool expLoaded = expState.maybeWhen(
                loaded: (_, __, ___, ____, _____, ______, _______, ________,
                        _________) =>
                    true,
                orElse: () => false,
              );
              return _DashboardGridCard(
                title: "Expense Tracker",
                description: "Daily spending & budgets.",
                badge: "Today ₹${_todayExpense.toStringAsFixed(0)}",
                isBadgeLoading: !expLoaded,
                icon: Icons.account_balance_wallet_rounded,
                accentColor: expenseColor,
                trailingAction: Material(
                  color: expenseColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        _navigateTo(const ExpensePage(openAddOnStart: true)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 13,
                            color: expenseColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            "Add",
                            style: TextStyle(
                              color: expenseColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                onTap: () => _navigateTo(const Home_Page()),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BlocBuilder<WorkoutBloc, WorkoutState>(
            builder: (context, workoutState) {
              final bool isLoaded = workoutState is WorkoutLoaded;
              String badgeText = "";
              if (workoutState is WorkoutLoaded) {
                final dailyToday = workoutState.todayWorkout;
                final streak = workoutState.progressStats.currentStreak > 0
                    ? workoutState.progressStats.currentStreak
                    : workoutState.analytics.currentStreak;
                if (dailyToday != null && dailyToday.details.isNotEmpty) {
                  badgeText =
                      "${dailyToday.status.label} • ${dailyToday.completedCount}/${dailyToday.totalCount}";
                } else {
                  badgeText = "${streak}d streak • Ready";
                }
              }
              return _DashboardGridCard(
                title: "Workout Tracker",
                description: "Workouts, sessions & streaks.",
                badge: badgeText,
                isBadgeLoading: !isLoaded,
                icon: Icons.fitness_center_rounded,
                accentColor: workoutColor,
                onTap: () => _navigateTo(const WorkoutPage()),
              );
            },
          ),
        ),
      ],
    );

    final row2 = Row(
      children: [
        Expanded(
          child: _DashboardGridCard(
            title: "Personal Diary",
            description: "Encrypted private entries.",
            badge: _hasTodayDiary ? "Saved today" : "Protected",
            isBadgeLoading: !_diaryLoaded,
            icon: Icons.menu_book_rounded,
            accentColor: diaryColor,
            onTap: () => _navigateTo(const DiaryPage()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BlocBuilder<NoteBloc, NoteState>(
            builder: (context, noteState) {
              final bool notesLoaded = noteState is NoteLoaded;
              final int totalNotes =
                  noteState is NoteLoaded ? noteState.allNotes.length : 0;
              return _DashboardGridCard(
                title: "Quick Notes",
                description: "Ideas, lists & reminders.",
                badge: "$totalNotes notes",
                isBadgeLoading: !notesLoaded,
                icon: Icons.sticky_note_2_rounded,
                accentColor: notesColor,
                trailingAction: Material(
                  color: notesColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _navigateTo(const NoteEditorPage()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 13,
                            color: notesColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            "Add",
                            style: TextStyle(
                              color: notesColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                onTap: () => _navigateTo(const NotesPage()),
              );
            },
          ),
        ),
      ],
    );

    if (fixedHeight != null) {
      return Column(
        children: [
          SizedBox(height: fixedHeight, child: row1),
          const SizedBox(height: 10),
          SizedBox(height: fixedHeight, child: row2),
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: row1),
        const SizedBox(height: 10),
        Expanded(child: row2),
      ],
    );
  }

  Widget _buildRemindersBannerCard(
    AppThemeColors colors, {
    double minHeight = 104,
  }) {
    return BlocBuilder<ReminderBloc, ReminderState>(
      builder: (context, state) {
        final bool remindersLoaded = state is ReminderLoaded;
        final int upcomingCount =
            state is ReminderLoaded ? state.upcomingReminders.length : 0;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = isDark
            ? const Color(0xFFFB7185)
            : const Color(0xFFE11D48); // Coral / Rose
        final tintedBg = Color.alphaBlend(
          accentColor.withValues(alpha: isDark ? 0.12 : 0.065),
          colors.surface,
        );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _navigateTo(const RemindersPage()),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: FintechCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                borderRadius: 16,
                backgroundColor: tintedBg,
                borderColor: accentColor.withValues(alpha: 0.32),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.34),
                        ),
                      ),
                      child: Icon(
                        Icons.alarm_rounded,
                        color: accentColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                "Calendar & Reminders",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (!remindersLoaded)
                                const AppShimmer(
                                  child: AppShimmerBox(
                                    width: 74,
                                    height: 20,
                                    borderRadius: 8,
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    "$upcomingCount upcoming",
                                    style: TextStyle(
                                      color: accentColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Never miss meetings, tasks, and important events.",
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 11.5,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _navigateTo(const ReminderEditorPage()),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 14,
                                color: accentColor,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                "Add",
                                style: TextStyle(
                                  color: accentColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SnapshotPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool isLoading;

  const _SnapshotPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 11, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: AppShimmer(
                child: AppShimmerBox(
                  width: 58,
                  height: 12,
                  borderRadius: 6,
                ),
              ),
            )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashboardGridCard extends StatelessWidget {
  final String title;
  final String description;
  final String badge;
  final bool isBadgeLoading;
  final IconData icon;
  final Color accentColor;
  final Widget? trailingAction;
  final VoidCallback onTap;

  const _DashboardGridCard({
    required this.title,
    required this.description,
    required this.badge,
    this.isBadgeLoading = false,
    required this.icon,
    required this.accentColor,
    this.trailingAction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tintedBg = Color.alphaBlend(
      accentColor.withValues(alpha: isDark ? 0.11 : 0.06),
      colors.surface,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: FintechCard(
          padding: const EdgeInsets.all(10),
          borderRadius: 16,
          backgroundColor: tintedBg,
          borderColor: accentColor.withValues(alpha: 0.3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Icon(icon, color: accentColor, size: 18),
                  ),
                  const Spacer(),
                  if (trailingAction != null)
                    trailingAction!
                  else
                    Icon(
                      Icons.arrow_outward_rounded,
                      color: colors.textMuted,
                      size: 15,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 11,
                  height: 1.2,
                ),
              ),
              const Spacer(),
              if (isBadgeLoading)
                const AppShimmer(
                  child: AppShimmerBox(
                    width: 72,
                    height: 20,
                    borderRadius: 8,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
