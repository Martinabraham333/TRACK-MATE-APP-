import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminder_editor_page.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';

enum _CalendarViewMode { calendar, list }

enum _ReminderFilter { all, upcoming, today, overdue, completed }

class _CalendarActivityItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _CalendarActivityItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  _CalendarViewMode _viewMode = _CalendarViewMode.calendar;
  _ReminderFilter _activeFilter = _ReminderFilter.all;
  late DateTime _focusedMonth;
  late DateTime _selectedDate;
  Timer? _clockRefreshTimer;
  NotificationPermissionStatus? _permStatus;

  static final DateFormat _expenseDateFmt = DateFormat('MMM dd yyyy');
  static final DateFormat _isoDateFmt = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
    context.read<ReminderBloc>().add(const LoadRemindersEvent());
    _refreshPermissionStatus();
    _clockRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _refreshPermissionStatus() async {
    final status = await NotificationService.instance.checkPermissionStatus();
    if (mounted) {
      setState(() => _permStatus = status);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _refreshPermissionStatus();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _clockRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor({ReminderModel? reminder, DateTime? initialDate}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReminderEditorPage(
          existing: reminder,
          initialDate: initialDate,
        ),
      ),
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Map<DateTime, List<ReminderModel>> _groupRemindersByDate(
    List<ReminderModel> reminders,
  ) {
    final map = <DateTime, List<ReminderModel>>{};
    for (final r in reminders) {
      final dt = _dateOnly(r.scheduledDateTime);
      map.putIfAbsent(dt, () => []).add(r);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    }
    return map;
  }

  Map<DateTime, List<_CalendarActivityItem>> _collectActivitiesByDate(
    BuildContext context,
    AppThemeColors colors,
  ) {
    final map = <DateTime, List<_CalendarActivityItem>>{};

    final expBloc = context.watch<ExpenseBloc?>();
    if (expBloc != null) {
      expBloc.state.maybeWhen(
        loaded: (_, expenses, __, ___, ____, _____, ______, _______, ________) {
          if (expenses is List) {
            for (final item in expenses) {
              if (item is! ExpenseModel) continue;
              try {
                final parsed = _expenseDateFmt.parseStrict(item.val3.trim());
                final key = _dateOnly(parsed);
                final title = item.val5.toString().trim().isNotEmpty
                    ? item.val5.toString().trim()
                    : 'Expense';
                map.putIfAbsent(key, () => []).add(
                      _CalendarActivityItem(
                        title: title,
                        subtitle: 'Expense • ₹${item.val2}',
                        icon: Icons.payments_outlined,
                        color: colors.accentCyan,
                      ),
                    );
              } catch (_) {}
            }
          }
        },
        orElse: () {},
      );
    }

    final workoutBloc = context.watch<WorkoutBloc?>();
    if (workoutBloc != null && workoutBloc.state is WorkoutLoaded) {
      final logs = (workoutBloc.state as WorkoutLoaded).allLogs;
      for (final WorkoutLogModel log in logs) {
        final parsed = DateTime.tryParse(log.date);
        if (parsed != null) {
          final key = _dateOnly(parsed);
          map.putIfAbsent(key, () => []).add(
                _CalendarActivityItem(
                  title: log.workoutName,
                  subtitle: 'Workout • ${log.durationMinutes} min',
                  icon: Icons.fitness_center_rounded,
                  color: colors.accentSecondary,
                ),
              );
        }
      }
    }

    final noteBloc = context.watch<NoteBloc?>();
    if (noteBloc != null && noteBloc.state is NoteLoaded) {
      final notes = (noteBloc.state as NoteLoaded).allNotes;
      for (final NoteModel note in notes) {
        final parsed = DateTime.tryParse(note.updatedAt) ??
            DateTime.tryParse(note.createdAt);
        if (parsed != null) {
          final key = _dateOnly(parsed.toLocal());
          map.putIfAbsent(key, () => []).add(
                _CalendarActivityItem(
                  title: note.title.trim().isEmpty ? 'Quick Note' : note.title,
                  subtitle: 'Note saved',
                  icon: Icons.sticky_note_2_outlined,
                  color: colors.warning,
                ),
              );
        }
      }
    }

    return map;
  }

  List<ReminderModel> _applyTabFilter(
    List<ReminderModel> items,
    DateTime now,
  ) {
    switch (_activeFilter) {
      case _ReminderFilter.all:
        return items;
      case _ReminderFilter.upcoming:
        return items.where((r) => r.isUpcoming(now)).toList();
      case _ReminderFilter.today:
        return items.where((r) => !r.isCompleted && r.isToday(now)).toList();
      case _ReminderFilter.overdue:
        return items.where((r) => r.isOverdue(now)).toList();
      case _ReminderFilter.completed:
        return items.where((r) => r.isCompleted).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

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
          'Calendar & Reminders',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_viewMode == _CalendarViewMode.calendar)
            TextButton(
              onPressed: _jumpToToday,
              child: Text(
                'Today',
                style: TextStyle(
                  color: colors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          BlocBuilder<ReminderBloc, ReminderState>(
            builder: (context, state) {
              if (state is! ReminderLoaded) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      '${state.upcomingReminders.length} upcoming',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ResponsiveBody(
        child: Column(
          children: [
            if (_permStatus != null &&
                (!_permStatus!.notificationsEnabled ||
                    !_permStatus!.exactAlarmsEnabled))
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_off_rounded,
                        color: colors.warning,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          !_permStatus!.notificationsEnabled
                              ? 'Notifications are disabled for this app.'
                              : 'Exact alarms are disabled — reminders may be delayed.',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await NotificationService.instance
                              .requestPermissions(requestExactAlarms: true);
                          await _refreshPermissionStatus();
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 30),
                        ),
                        child: Text(
                          'Enable',
                          style: TextStyle(
                            color: colors.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 10),
              child: _buildViewSwitcher(colors),
            ),
            Expanded(
              child: BlocConsumer<ReminderBloc, ReminderState>(
                listener: (context, state) {
                  if (state is ReminderLoaded && state.message.isNotEmpty) {
                    showActionSnackBar(context, state.message);
                  } else if (state is ReminderError) {
                    showActionSnackBar(context, state.message, isError: true);
                  }
                },
                builder: (context, state) {
                  if (state is ReminderInitial || state is ReminderLoading) {
                    return const AppShimmerList();
                  }
                  if (state is ReminderError) {
                    return EmptyStateCard(
                      icon: Icons.error_outline_rounded,
                      title: 'Could Not Load Reminders',
                      subtitle: state.message,
                    );
                  }

                  final loaded = state as ReminderLoaded;
                  final now = DateTime.now();

                  return Column(
                    children: [
                      AppProcessingBar(isProcessing: loaded.isProcessing),
                      Expanded(
                        child: RefreshIndicator(
                          color: colors.accent,
                          onRefresh: () async {
                            context
                                .read<ReminderBloc>()
                                .add(const LoadRemindersEvent());
                            await _refreshPermissionStatus();
                          },
                          child: _viewMode == _CalendarViewMode.calendar
                              ? _buildCalendarBody(
                                  context: context,
                                  loaded: loaded,
                                  colors: colors,
                                  hPad: hPad,
                                  now: now,
                                )
                              : _buildListBody(
                                  context: context,
                                  loaded: loaded,
                                  colors: colors,
                                  width: width,
                                  hPad: hPad,
                                  now: now,
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text(
          'Add Reminder',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => _openEditor(
          initialDate: _viewMode == _CalendarViewMode.calendar
              ? _selectedDate
              : null,
        ),
      ),
    );
  }

  Widget _buildViewSwitcher(AppThemeColors colors) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ViewTabButton(
              icon: Icons.calendar_month_rounded,
              label: 'Calendar',
              selected: _viewMode == _CalendarViewMode.calendar,
              colors: colors,
              onTap: () => setState(() => _viewMode = _CalendarViewMode.calendar),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ViewTabButton(
              icon: Icons.view_list_rounded,
              label: 'List',
              selected: _viewMode == _CalendarViewMode.list,
              colors: colors,
              onTap: () => setState(() => _viewMode = _CalendarViewMode.list),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarBody({
    required BuildContext context,
    required ReminderLoaded loaded,
    required AppThemeColors colors,
    required double hPad,
    required DateTime now,
  }) {
    final remindersByDate = _groupRemindersByDate(loaded.allReminders);
    final activitiesByDate = _collectActivitiesByDate(context, colors);
    final selectedReminders = remindersByDate[_selectedDate] ?? const [];
    final selectedActivities = activitiesByDate[_selectedDate] ?? const [];

    final upcomingList = List<ReminderModel>.from(loaded.upcomingReminders)
      ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 2, hPad, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMonthlyCalendarCard(
            colors: colors,
            now: now,
            remindersByDate: remindersByDate,
            activitiesByDate: activitiesByDate,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE, MMM dd, yyyy').format(_selectedDate),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${selectedReminders.length} reminder(s) • ${selectedActivities.length} activity item(s)',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openEditor(initialDate: _selectedDate),
                icon: Icon(Icons.add_rounded, size: 18, color: colors.accent),
                label: Text(
                  'Add Here',
                  style: TextStyle(
                    color: colors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (selectedReminders.isEmpty && selectedActivities.isEmpty)
            FintechCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    color: colors.textMuted,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No reminders or scheduled activities on ${_isoDateFmt.format(_selectedDate)}. Tap "Add Here" to schedule one.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (final reminder in selectedReminders) ...[
            _buildReminderCard(context, reminder, colors, now),
            const SizedBox(height: 10),
          ],
          if (selectedActivities.isNotEmpty) ...[
            const SizedBox(height: 4),
            FintechCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activities on This Date',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (int i = 0; i < selectedActivities.length; i++) ...[
                    if (i > 0) Divider(color: colors.border, height: 14),
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: selectedActivities[i]
                                .color
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            selectedActivities[i].icon,
                            color: selectedActivities[i].color,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedActivities[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                selectedActivities[i].subtitle,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (upcomingList.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Upcoming Reminders',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (final reminder in upcomingList.take(5)) ...[
              _buildReminderCard(context, reminder, colors, now),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildMonthlyCalendarCard({
    required AppThemeColors colors,
    required DateTime now,
    required Map<DateTime, List<ReminderModel>> remindersByDate,
    required Map<DateTime, List<_CalendarActivityItem>> activitiesByDate,
  }) {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final startOffset = firstDay.weekday % 7; // Sunday = 0
    final totalCells = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    final today = _dateOnly(now);

    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous Month',
                onPressed: () => _changeMonth(-1),
                icon: Icon(Icons.chevron_left_rounded, color: colors.textPrimary),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_focusedMonth),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next Month',
                onPressed: () => _changeMonth(1),
                icon:
                    Icon(Icons.chevron_right_rounded, color: colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.0,
            ),
            itemCount: totalCells,
            itemBuilder: (context, index) {
              final dayNum = index - startOffset + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(
                _focusedMonth.year,
                _focusedMonth.month,
                dayNum,
              );
              final isSelected = date == _selectedDate;
              final isToday = date == today;
              final dayReminders = remindersByDate[date] ?? const [];
              final dayActivities = activitiesByDate[date] ?? const [];
              final hasOverdue = dayReminders.any((r) => r.isOverdue(now));

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _selectedDate = date),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colors.accent
                        : isToday
                            ? colors.accent.withValues(alpha: 0.14)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isToday && !isSelected
                        ? Border.all(color: colors.accent, width: 1.4)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          color: isSelected
                              ? colors.onAccent
                              : isToday
                                  ? colors.accent
                                  : colors.textPrimary,
                          fontSize: 13,
                          fontWeight: (isSelected || isToday)
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (dayReminders.isNotEmpty)
                            Container(
                              width: 5.5,
                              height: 5.5,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colors.onAccent
                                    : hasOverdue
                                        ? colors.danger
                                        : colors.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          if (dayActivities.isNotEmpty)
                            Container(
                              width: 5.5,
                              height: 5.5,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colors.onAccent.withValues(alpha: 0.75)
                                    : colors.accentCyan,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: colors.accent, label: 'Reminders', colors: colors),
              const SizedBox(width: 14),
              _LegendDot(
                color: colors.accentCyan,
                label: 'Activities',
                colors: colors,
              ),
              const SizedBox(width: 14),
              _LegendDot(color: colors.danger, label: 'Overdue', colors: colors),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListBody({
    required BuildContext context,
    required ReminderLoaded loaded,
    required AppThemeColors colors,
    required double width,
    required double hPad,
    required DateTime now,
  }) {
    final items = _applyTabFilter(loaded.filteredReminders, now);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {});
                context.read<ReminderBloc>().add(SearchRemindersEvent(value));
              },
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              cursorColor: colors.accent,
              decoration: InputDecoration(
                hintText: 'Search reminders by title',
                hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          color: colors.textSecondary,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          context
                              .read<ReminderBloc>()
                              .add(const SearchRemindersEvent(''));
                        },
                      )
                    : null,
                border: InputBorder.none,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: hPad),
            children: [
              _FilterChip(
                label: 'All (${loaded.allReminders.length})',
                selected: _activeFilter == _ReminderFilter.all,
                onTap: () => setState(() => _activeFilter = _ReminderFilter.all),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Upcoming (${loaded.upcomingReminders.length})',
                selected: _activeFilter == _ReminderFilter.upcoming,
                onTap: () =>
                    setState(() => _activeFilter = _ReminderFilter.upcoming),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Today (${loaded.todayReminders.length})',
                selected: _activeFilter == _ReminderFilter.today,
                onTap: () =>
                    setState(() => _activeFilter = _ReminderFilter.today),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Overdue (${loaded.overdueReminders.length})',
                selected: _activeFilter == _ReminderFilter.overdue,
                onTap: () =>
                    setState(() => _activeFilter = _ReminderFilter.overdue),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Completed (${loaded.completedReminders.length})',
                selected: _activeFilter == _ReminderFilter.completed,
                onTap: () =>
                    setState(() => _activeFilter = _ReminderFilter.completed),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? EmptyStateCard(
                  icon: loaded.searchQuery.trim().isNotEmpty
                      ? Icons.search_off_rounded
                      : Icons.alarm_add_rounded,
                  title: loaded.searchQuery.trim().isNotEmpty
                      ? 'No Matching Reminders'
                      : 'No Reminders Here',
                  subtitle: loaded.searchQuery.trim().isNotEmpty
                      ? 'Try a different title or keyword.'
                      : 'Tap Add Reminder below to schedule meetings, tasks, or events.',
                )
              : AppResponsive.isTablet(width)
                  ? GridView.builder(
                      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 92),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.85,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) => _buildReminderCard(
                        context,
                        items[index],
                        colors,
                        now,
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 92),
                      itemCount: items.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildReminderCard(
                          context,
                          items[index],
                          colors,
                          now,
                        ),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildReminderCard(
    BuildContext context,
    ReminderModel reminder,
    AppThemeColors colors,
    DateTime now,
  ) {
    final dt = reminder.scheduledDateTime;
    final dateStr = DateFormat('EEE, MMM dd, yyyy • hh:mm a').format(dt);
    final isOverdue = reminder.isOverdue(now);
    final isToday = !reminder.isCompleted && reminder.isToday(now);

    final (String statusText, Color statusColor) = reminder.isCompleted
        ? ('Completed', colors.accent)
        : isOverdue
            ? ('Overdue', colors.danger)
            : isToday
                ? ('Today', colors.accentCyan)
                : ('Upcoming', colors.accentSecondary);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openEditor(reminder: reminder),
      child: FintechCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        borderColor: isOverdue ? colors.danger.withValues(alpha: 0.45) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => context.read<ReminderBloc>().add(
                        ToggleReminderCompleteEvent(
                          id: reminder.id,
                          isCompleted: !reminder.isCompleted,
                        ),
                      ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: reminder.isCompleted
                          ? colors.accent.withValues(alpha: 0.16)
                          : colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: reminder.isCompleted
                            ? colors.accent
                            : colors.border,
                      ),
                    ),
                    child: Icon(
                      reminder.isCompleted
                          ? Icons.check_rounded
                          : Icons.circle_outlined,
                      size: 16,
                      color: reminder.isCompleted
                          ? colors.accent
                          : colors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    reminder.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      decoration: reminder.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete reminder',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    final confirm = await yes_or_no_alert(
                      context,
                      'Delete Reminder',
                      'Delete "${reminder.title}"?',
                    );
                    if (confirm == true && context.mounted) {
                      context
                          .read<ReminderBloc>()
                          .add(DeleteReminderEvent(reminder.id));
                    }
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            if (reminder.description.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                reminder.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.event_rounded,
                  size: 14,
                  color: colors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    dateStr,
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
          ],
        ),
      ),
    );
  }
}

class _ViewTabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final AppThemeColors colors;
  final VoidCallback onTap;

  const _ViewTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? colors.onAccent : colors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? colors.onAccent : colors.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final AppThemeColors colors;

  const _LegendDot({
    required this.color,
    required this.label,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: colors.accent.withValues(alpha: 0.18),
      backgroundColor: colors.surface,
      side: BorderSide(color: selected ? colors.accent : colors.border),
      labelStyle: TextStyle(
        color: selected ? colors.accent : colors.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
