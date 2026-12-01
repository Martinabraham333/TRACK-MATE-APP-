import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminder_editor_page.dart';

enum _ReminderFilter { all, upcoming, today, overdue, completed }

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  final TextEditingController _searchController = TextEditingController();
  _ReminderFilter _activeFilter = _ReminderFilter.all;

  @override
  void initState() {
    super.initState();
    context.read<ReminderBloc>().add(const LoadRemindersEvent());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor({ReminderModel? reminder}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReminderEditorPage(existing: reminder),
      ),
    );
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
          'Reminders',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          BlocBuilder<ReminderBloc, ReminderState>(
            builder: (context, state) {
              if (state is! ReminderLoaded) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 16),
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
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 10),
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
                    context
                        .read<ReminderBloc>()
                        .add(SearchRemindersEvent(value));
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
            BlocBuilder<ReminderBloc, ReminderState>(
              builder: (context, state) {
                final loaded = state is ReminderLoaded ? state : null;
                final chips = [
                  (_ReminderFilter.all, 'All', loaded?.allReminders.length ?? 0),
                  (
                    _ReminderFilter.upcoming,
                    'Upcoming',
                    loaded?.upcomingReminders.length ?? 0
                  ),
                  (
                    _ReminderFilter.today,
                    'Today',
                    loaded?.todayReminders.length ?? 0
                  ),
                  (
                    _ReminderFilter.overdue,
                    'Overdue',
                    loaded?.overdueReminders.length ?? 0
                  ),
                  (
                    _ReminderFilter.completed,
                    'Completed',
                    loaded?.completedReminders.length ?? 0
                  ),
                ];

                return SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    itemCount: chips.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final (filter, label, count) = chips[idx];
                      final selected = _activeFilter == filter;
                      return ChoiceChip(
                        label: Text('$label ($count)'),
                        selected: selected,
                        selectedColor: colors.accent.withValues(alpha: 0.18),
                        backgroundColor: colors.surface,
                        labelStyle: TextStyle(
                          color:
                              selected ? colors.accent : colors.textSecondary,
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: selected ? colors.accent : colors.border,
                        ),
                        onSelected: (_) =>
                            setState(() => _activeFilter = filter),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Expanded(
              child: BlocBuilder<ReminderBloc, ReminderState>(
                builder: (context, state) {
                  if (state is ReminderLoading || state is ReminderInitial) {
                    return Center(
                      child: CircularProgressIndicator(color: colors.accent),
                    );
                  }
                  if (state is ReminderError) {
                    return EmptyStateCard(
                      icon: Icons.error_outline_rounded,
                      title: 'Unable to Load Reminders',
                      subtitle: state.message,
                    );
                  }
                  final loaded = state as ReminderLoaded;
                  final now = DateTime.now();
                  final items = _applyTabFilter(loaded.filteredReminders, now);

                  if (items.isEmpty) {
                    final hasQuery = loaded.searchQuery.trim().isNotEmpty;
                    return EmptyStateCard(
                      icon: hasQuery
                          ? Icons.search_off_rounded
                          : Icons.alarm_add_rounded,
                      title: hasQuery
                          ? 'No Matching Reminders'
                          : 'No Reminders Here',
                      subtitle: hasQuery
                          ? 'Try a different title or keyword.'
                          : 'Tap Add Reminder below to schedule meetings, tasks, or events.',
                    );
                  }

                  if (AppResponsive.isTablet(width)) {
                    return GridView.builder(
                      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 92),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.85,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) =>
                          _buildReminderCard(context, items[index], colors, now),
                    );
                  }

                  return ListView.builder(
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
        onPressed: () => _openEditor(),
      ),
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
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            reminder.isCompleted ? colors.accent : colors.border,
                      ),
                    ),
                    child: reminder.isCompleted
                        ? Icon(
                            Icons.check_rounded,
                            size: 17,
                            color: colors.accent,
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    reminder.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: reminder.isCompleted
                          ? colors.textMuted
                          : colors.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      decoration: reminder.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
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
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete Reminder',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    final confirm = await yes_or_no_alert(
                      context,
                      'Delete Reminder',
                      "Are you sure you want to delete '${reminder.title}'?",
                    );
                    if (confirm == true && context.mounted) {
                      context
                          .read<ReminderBloc>()
                          .add(DeleteReminderEvent(reminder.id));
                    }
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: colors.danger,
                    size: 19,
                  ),
                ),
              ],
            ),
            if (reminder.description.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                reminder.description.trim(),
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
                  Icons.alarm_rounded,
                  size: 14,
                  color: statusColor,
                ),
                const SizedBox(width: 5),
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
