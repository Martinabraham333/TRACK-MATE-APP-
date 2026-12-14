import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class MonthlyExpenseCalendarPage extends StatefulWidget {
  final String? initialMonth;
  final String? initialYear;

  const MonthlyExpenseCalendarPage({
    super.key,
    this.initialMonth,
    this.initialYear,
  });

  @override
  State<MonthlyExpenseCalendarPage> createState() =>
      _MonthlyExpenseCalendarPageState();
}

class _MonthlyExpenseCalendarPageState
    extends State<MonthlyExpenseCalendarPage> {
  late DateTime _viewMonth;
  Map<String, List<ExpenseModel>> _expensesByDate = {};
  Map<String, double> _totalsByDate = {};
  bool _loading = true;
  String? _error;

  static final DateFormat _dbDateFormat = DateFormat('MMM dd yyyy');

  @override
  void initState() {
    super.initState();
    _viewMonth = _resolveInitialMonth();
    _loadData();
  }

  DateTime _resolveInitialMonth() {
    final now = DateTime.now();
    if (widget.initialMonth != null && widget.initialYear != null) {
      try {
        final parsed = DateFormat('MMM yyyy')
            .parse('${widget.initialMonth} ${widget.initialYear}');
        return DateTime(parsed.year, parsed.month, 1);
      } catch (_) {}
    }
    return DateTime(now.year, now.month, 1);
  }

  Future<void> _loadData() async {
    try {
      final expenseRepo = context.read<ExpenseRepository>();
      final List<ExpenseModel> allExpenses = await expenseRepo.fetchExpense();

      final Map<String, List<ExpenseModel>> groupedExp = {};
      final Map<String, double> totalsExp = {};
      for (final item in allExpenses) {
        final key = item.val3.trim();
        final amount = double.tryParse(item.val2) ?? 0.0;
        groupedExp.putIfAbsent(key, () => []).add(item);
        totalsExp[key] = (totalsExp[key] ?? 0.0) + amount;
      }

      if (!mounted) return;
      setState(() {
        _expensesByDate = groupedExp;
        _totalsByDate = totalsExp;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load monthly calendar: $e';
        _loading = false;
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + delta, 1);
    });
  }

  String _formatCompactAmount(double amount) {
    if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      final k = amount / 1000;
      return k == k.roundToDouble()
          ? '₹${k.toInt()}k'
          : '₹${k.toStringAsFixed(1)}k';
    }
    return amount == amount.roundToDouble()
        ? '₹${amount.toInt()}'
        : '₹${amount.toStringAsFixed(0)}';
  }

  String _formatFullAmount(double amount) {
    return '₹${NumberFormat('#,##0.00', 'en_IN').format(amount)}';
  }

  double _monthExpenseTotal() {
    final daysInMonth =
        DateTime(_viewMonth.year, _viewMonth.month + 1, 0).day;
    double sum = 0.0;
    for (int d = 1; d <= daysInMonth; d++) {
      final key = _dbDateFormat.format(
        DateTime(_viewMonth.year, _viewMonth.month, d),
      );
      sum += _totalsByDate[key] ?? 0.0;
    }
    return sum;
  }

  void _openDayDetails(DateTime date) {
    final key = _dbDateFormat.format(date);
    final expItems = _expensesByDate[key] ?? const <ExpenseModel>[];
    final expTotal = _totalsByDate[key] ?? 0.0;
    final colors = context.appColors;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final sheetColors = sheetCtx.appColors;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(
                  title: DateFormat('EEE, MMM dd, yyyy').format(date),
                  subtitle: 'Total Expense: ${_formatFullAmount(expTotal)}',
                ),
                if (expItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          size: 34,
                          color: sheetColors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No expenses recorded for this day.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: sheetColors.textSecondary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (expItems.isNotEmpty) ...[
                            Text(
                              'Expenses (${_formatFullAmount(expTotal)})',
                              style: TextStyle(
                                color: sheetColors.danger,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...expItems.map((exp) {
                              final amt = double.tryParse(exp.val2) ?? 0.0;
                              final note = exp.note.trim();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    CategoryAvatar(name: exp.val5, size: 36),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            exp.val5,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: sheetColors.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (note.isNotEmpty)
                                            Text(
                                              note,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color:
                                                    sheetColors.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '-${_formatFullAmount(amt)}',
                                      style: TextStyle(
                                        color: sheetColors.danger,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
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
          'Monthly Expense Calendar',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<ExpenseBloc, ExpenseState>(
            listener: (context, state) {
              state.whenOrNull(
                loaded: (_, __, ___, ____, _____, ______, _______, ________,
                    _________) {
                  _loadData();
                },
              );
            },
          ),
        ],
        child: SafeArea(
          child: ResponsiveBody(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: colors.accent))
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(hPad),
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.danger),
                          ),
                        ),
                      )
                    : _buildCalendarBody(context, colors, hPad),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarBody(
    BuildContext context,
    AppThemeColors colors,
    double hPad,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth =
        DateTime(_viewMonth.year, _viewMonth.month + 1, 0).day;
    final leadingEmpty =
        DateTime(_viewMonth.year, _viewMonth.month, 1).weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final monthExpense = _monthExpenseTotal();

    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FintechCard(
            gradient: colors.heroGradient,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous Month',
                      onPressed: () => _changeMonth(-1),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: colors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            DateFormat('MMMM yyyy').format(_viewMonth),
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Month Total: ${_formatFullAmount(monthExpense)}',
                            style: TextStyle(
                              color: colors.accentCyan,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next Month',
                      onPressed: () => _changeMonth(1),
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FintechCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: weekdays
                      .map(
                        (w) => Expanded(
                          child: Center(
                            child: Text(
                              w,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: totalCells,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 0.72,
                  ),
                  itemBuilder: (context, index) {
                    if (index < leadingEmpty) {
                      return const SizedBox.shrink();
                    }
                    final day = index - leadingEmpty + 1;
                    final cellDate =
                        DateTime(_viewMonth.year, _viewMonth.month, day);
                    final dateKey = _dbDateFormat.format(cellDate);
                    final dayExpense = _totalsByDate[dateKey] ?? 0.0;
                    final hasExpense = dayExpense > 0;
                    final isToday = cellDate.year == today.year &&
                        cellDate.month == today.month &&
                        cellDate.day == today.day;

                    final Color bgColor = isToday
                        ? colors.accent.withValues(alpha: 0.16)
                        : (hasExpense
                            ? colors.accentCyan.withValues(alpha: 0.11)
                            : colors.surfaceElevated.withValues(alpha: 0.45));

                    final Color borderColor = isToday
                        ? colors.accent
                        : (hasExpense
                            ? colors.accentCyan.withValues(alpha: 0.35)
                            : colors.border.withValues(alpha: 0.4));

                    return Material(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(11),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () => _openDayDetails(cellDate),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: borderColor,
                              width: isToday ? 1.6 : 1,
                            ),
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$day',
                                    style: TextStyle(
                                      color: isToday
                                          ? colors.accent
                                          : colors.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: isToday
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  if (hasExpense)
                                    Text(
                                      _formatCompactAmount(dayExpense),
                                      style: TextStyle(
                                        color: colors.accentCyan,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
