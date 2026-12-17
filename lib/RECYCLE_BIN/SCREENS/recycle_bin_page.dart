import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/RECYCLE_BIN/BLOC/recycle_bin_bloc.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';

class RecycleBinPage extends StatefulWidget {
  const RecycleBinPage({super.key});

  @override
  State<RecycleBinPage> createState() => _RecycleBinPageState();
}

class _RecycleBinPageState extends State<RecycleBinPage> {
  RecycleBinItemType? _selectedType;

  @override
  void initState() {
    super.initState();
    context
        .read<RecycleBinBloc>()
        .add(LoadRecycleBinEvent(filterType: _selectedType));
  }

  void _refreshRelatedBlocs(BuildContext context, RecycleBinItemType type) {
    final now = DateTime.now();
    switch (type) {
      case RecycleBinItemType.expense:
        context.read<ExpenseBloc?>()?.add(
              ExpenseEvent.fetchExpense(
                DateFormat('MMM').format(now),
                DateFormat('yyyy').format(now),
                DateFormat('MMM dd yyyy').format(now),
                false,
              ),
            );
        context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
        break;
      case RecycleBinItemType.income:
        context.read<IncomeBloc?>()?.add(
              LoadIncomeEvent(
                month: DateFormat('MMM').format(now),
                year: DateFormat('yyyy').format(now),
              ),
            );
        context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
        break;
      case RecycleBinItemType.note:
        context.read<NoteBloc?>()?.add(const LoadNotesEvent());
        break;
      case RecycleBinItemType.reminder:
        context.read<ReminderBloc?>()?.add(const LoadRemindersEvent());
        break;
    }
  }

  String _formatDeletedAt(String raw) {
    try {
      final parsed = DateTime.parse(raw);
      return DateFormat('MMM dd, hh:mm a').format(parsed);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
          'Recycle Bin',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          BlocBuilder<RecycleBinBloc, RecycleBinState>(
            builder: (context, state) {
              final hasItems =
                  state is RecycleBinLoaded && state.items.isNotEmpty;
              if (!hasItems) return const SizedBox.shrink();
              return TextButton.icon(
                onPressed: () async {
                  final ok = await yes_or_no_alert(
                    context,
                    'Empty Recycle Bin',
                    _selectedType == null
                        ? 'Permanently delete all items in the Recycle Bin?'
                        : 'Permanently delete all ${_selectedType!.label.toLowerCase()} items in the Recycle Bin?',
                  );
                  if (ok == true && context.mounted) {
                    context
                        .read<RecycleBinBloc>()
                        .add(EmptyRecycleBinEvent(type: _selectedType));
                  }
                },
                icon: Icon(
                  Icons.delete_forever_rounded,
                  color: colors.danger,
                  size: 18,
                ),
                label: Text(
                  'Empty',
                  style: TextStyle(
                    color: colors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: BlocConsumer<RecycleBinBloc, RecycleBinState>(
        listener: (context, state) {
          if (state is RecycleBinLoaded) {
            if (state.lastRestoredType != null) {
              _refreshRelatedBlocs(context, state.lastRestoredType!);
            }
            if (state.message.isNotEmpty) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.message)));
            }
          } else if (state is RecycleBinError) {
            alertBoxMessage(context, state.message);
          }
        },
        builder: (context, state) {
          return SafeArea(
            child: ResponsiveBody(
              child: Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 10),
                    child: Row(
                      children: [
                        _FilterChipPill(
                          label: 'All',
                          selected: _selectedType == null,
                          onTap: () {
                            setState(() => _selectedType = null);
                            context
                                .read<RecycleBinBloc>()
                                .add(const LoadRecycleBinEvent());
                          },
                        ),
                        for (final type in RecycleBinItemType.values) ...[
                          const SizedBox(width: 8),
                          _FilterChipPill(
                            label: '${type.label}s',
                            selected: _selectedType == type,
                            onTap: () {
                              setState(() => _selectedType = type);
                              context.read<RecycleBinBloc>().add(
                                    LoadRecycleBinEvent(filterType: type),
                                  );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: switch (state) {
                      RecycleBinLoading() || RecycleBinInitial() =>
                        const AppShimmerList(),
                      RecycleBinError(:final message) => Center(
                          child: Padding(
                            padding: EdgeInsets.all(hPad),
                            child: Text(
                              message,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colors.danger),
                            ),
                          ),
                        ),
                      RecycleBinLoaded(:final items) => items.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: EmptyStateCard(
                                icon: Icons.delete_outline_rounded,
                                title: 'Recycle Bin is Empty',
                                subtitle:
                                    'Deleted expenses, income, notes, and reminders appear here so you can restore them anytime.',
                              ),
                            )
                          : RefreshIndicator(
                              color: colors.accent,
                              onRefresh: () async {
                                context
                                    .read<RecycleBinBloc>()
                                    .add(const LoadRecycleBinEvent());
                                await Future.delayed(
                                  const Duration(milliseconds: 350),
                                );
                              },
                              child: ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 24),
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = items[index];
                                final Color itemColor = _colorForType(
                                  item.type,
                                  isDark,
                                  colors,
                                );
                                return FintechCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 19,
                                            backgroundColor: itemColor
                                                .withValues(alpha: 0.14),
                                            child: Icon(
                                              _iconForType(item.type),
                                              color: itemColor,
                                              size: 19,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        item.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: colors
                                                              .textPrimary,
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: itemColor
                                                            .withValues(
                                                          alpha: 0.14,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        item.type.label,
                                                        style: TextStyle(
                                                          color: itemColor,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (item.subtitle
                                                    .isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    item.subtitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color:
                                                          colors.textSecondary,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Deleted ${_formatDeletedAt(item.deletedAt)}',
                                                  style: TextStyle(
                                                    color: colors.textMuted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Divider(color: colors.border, height: 1),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            onPressed: () async {
                                              final ok = await yes_or_no_alert(
                                                context,
                                                'Delete Forever',
                                                'Permanently delete "${item.title}"? This cannot be undone.',
                                              );
                                              if (ok == true &&
                                                  context.mounted) {
                                                context
                                                    .read<RecycleBinBloc>()
                                                    .add(
                                                      DeletePermanentlyEvent(
                                                        item.binId,
                                                      ),
                                                    );
                                              }
                                            },
                                            icon: Icon(
                                              Icons.delete_forever_rounded,
                                              size: 17,
                                              color: colors.danger,
                                            ),
                                            label: Text(
                                              'Delete',
                                              style: TextStyle(
                                                color: colors.danger,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton.icon(
                                            onPressed: () {
                                              context
                                                  .read<RecycleBinBloc>()
                                                  .add(
                                                    RestoreRecycleBinItemEvent(
                                                      item,
                                                    ),
                                                  );
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: colors.accent,
                                              foregroundColor: colors.onAccent,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 8,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.restore_rounded,
                                              size: 17,
                                            ),
                                            label: const Text(
                                              'Restore',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            ),
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  IconData _iconForType(RecycleBinItemType type) {
    switch (type) {
      case RecycleBinItemType.expense:
        return Icons.north_east_rounded;
      case RecycleBinItemType.income:
        return Icons.south_west_rounded;
      case RecycleBinItemType.note:
        return Icons.sticky_note_2_rounded;
      case RecycleBinItemType.reminder:
        return Icons.alarm_rounded;
    }
  }

  Color _colorForType(
    RecycleBinItemType type,
    bool isDark,
    AppThemeColors colors,
  ) {
    switch (type) {
      case RecycleBinItemType.expense:
        return isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
      case RecycleBinItemType.income:
        return isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);
      case RecycleBinItemType.note:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case RecycleBinItemType.reminder:
        return colors.accentCyan;
    }
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: selected ? colors.accent : colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? colors.onAccent : colors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
