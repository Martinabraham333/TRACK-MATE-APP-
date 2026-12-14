import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/accounts_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/weekly_expense_card.dart';

enum _GraphGranularity { daily, weekly, monthly }

enum _HistoryTypeFilter { all, income, expense }

enum _HistoryDateFilter { month, day, range }

class TrackOverviewView extends StatefulWidget {
  final DateTime viewMonth;
  final ValueChanged<int> onChangeMonth;
  final Future<void> Function(Widget page) onNavigateAndRefresh;

  const TrackOverviewView({
    super.key,
    required this.viewMonth,
    required this.onChangeMonth,
    required this.onNavigateAndRefresh,
  });

  @override
  State<TrackOverviewView> createState() => _TrackOverviewViewState();
}

class _TrackOverviewViewState extends State<TrackOverviewView> {
  _GraphGranularity _granularity = _GraphGranularity.daily;
  _HistoryTypeFilter _typeFilter = _HistoryTypeFilter.all;
  _HistoryDateFilter _dateFilter = _HistoryDateFilter.month;
  DateTime _selectedDay = DateTime.now();
  DateTime _rangeStart =
      DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _rangeEnd = DateTime.now();
  List<ExpenseModel> _allExpenses = const [];

  static final DateFormat _dbFmt = DateFormat('MMM dd yyyy');

  @override
  void initState() {
    super.initState();
    _loadAllExpenses();
  }

  @override
  void didUpdateWidget(covariant TrackOverviewView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewMonth != widget.viewMonth) {
      _loadAllExpenses();
    }
  }

  Future<void> _loadAllExpenses() async {
    try {
      final repo = context.read<ExpenseRepository?>();
      if (repo == null) return;
      final list = await repo.fetchExpense();
      if (mounted && list is List<ExpenseModel>) {
        setState(() => _allExpenses = list);
      }
    } catch (_) {}
  }

  String _formatAmount(double amount) {
    final formatted = NumberFormat('#,##0.00', 'en_IN').format(amount.abs());
    return amount < 0 ? '-₹$formatted' : '₹$formatted';
  }

  String _compactAmount(double amount) {
    if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '₹${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '₹${amount.toStringAsFixed(0)}';
  }

  DateTime? _parseDate(String raw) {
    try {
      return _dbFmt.parseStrict(raw.trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    final incomeColor =
        isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);
    final expenseColor =
        isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
    final balanceColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);

    return ResponsiveBody(
      child: BlocBuilder<ExpenseBloc, ExpenseState>(
        builder: (context, expenseState) {
          final double monthExpenses = expenseState.maybeWhen(
            loaded: (_, __, monthExp, ___, ____, _____, ______, _______,
                    ________) =>
                double.tryParse(monthExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double dayExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, dayExp, ____, _____, ______, _______,
                    ________) =>
                double.tryParse(dayExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double averageExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, ____, _____, avgExp, ______, _______,
                    ________) =>
                double.tryParse(avgExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double predictedExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, ____, _____, ______, predExp, _______,
                    ________) =>
                double.tryParse(predExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final List expenseCategoryBreakdown = expenseState.maybeWhen(
            loaded: (_, __, ___, ____, catExp, _____, ______, _______,
                    ________) =>
                catExp,
            orElse: () => const [],
          );
          final List fallbackExpenseList = expenseState.maybeWhen(
            loaded: (_, list, __, ___, ____, _____, ______, _______,
                    ________) =>
                list,
            orElse: () => const [],
          );

          final List<ExpenseModel> effectiveExpenses = _allExpenses.isNotEmpty
              ? _allExpenses
              : fallbackExpenseList
                  .map(
                    (e) => ExpenseModel(
                      val1: (e['EXPENSE_ID'] ?? '').toString(),
                      val2: (e['AMOUNT'] ?? '0').toString(),
                      val3: (e['DATE'] ?? '').toString(),
                      val4: (e['CATEG_ID'] ?? '').toString(),
                      val5: (e['CATEG_NAME'] ?? '').toString(),
                      note: (e['NOTE'] ?? '').toString(),
                      title: (e['TITLE'] ?? '').toString(),
                      accountId: e['ACCOUNT_ID'] as int?,
                      accountName: (e['ACCOUNT_NAME'] ?? '').toString(),
                    ),
                  )
                  .toList();

          return BlocBuilder<IncomeBloc, IncomeState>(
            builder: (context, incomeState) {
              final double monthIncome =
                  incomeState is IncomeLoaded ? incomeState.monthTotal : 0.0;
              final double lifetimeIncomeFallback =
                  incomeState is IncomeLoaded ? incomeState.lifetimeTotal : 0.0;
              final List<IncomeModel> allIncome = incomeState is IncomeLoaded
                  ? incomeState.allIncome
                  : const [];
              final List<IncomeModel> monthIncomeList =
                  incomeState is IncomeLoaded
                      ? incomeState.monthIncomeList
                      : const [];

              final accBloc = context.read<AccountBloc?>();
              final accState = accBloc?.state;
              final List<AccountModel> accounts = accState is AccountLoaded
                  ? accState.accounts
                  : const [];
              final double totalBalance = accState is AccountLoaded
                  ? accState.totalAvailableBalance
                  : lifetimeIncomeFallback - monthExpenses;
              final double totalIncome = accState is AccountLoaded
                  ? accState.totalRecordedIncome
                  : lifetimeIncomeFallback;
              final double totalExpenses = accState is AccountLoaded
                  ? accState.totalRecordedExpenses
                  : effectiveExpenses.fold<double>(
                      0.0,
                      (s, e) => s + (double.tryParse(e.val2) ?? 0.0),
                    );

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSectionTitle(
                      colors,
                      'Financial Snapshot',
                      'Lifetime totals & current available balance',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Current Balance',
                            value: _formatAmount(totalBalance),
                            color: balanceColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Total Income',
                            value: _formatAmount(totalIncome),
                            color: incomeColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Total Expenses',
                            value: _formatAmount(totalExpenses),
                            color: expenseColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _buildSectionTitle(
                      colors,
                      'Monthly Income vs Expense',
                      'Selected month comparison',
                    ),
                    const SizedBox(height: 10),
                    _buildMonthlyComparisonCard(
                      colors: colors,
                      monthIncome: monthIncome,
                      monthExpenses: monthExpenses,
                      incomeColor: incomeColor,
                      expenseColor: expenseColor,
                      balanceColor: balanceColor,
                    ),
                    const SizedBox(height: 18),
                    _buildSectionTitle(
                      colors,
                      'Spending Trends & Graphs',
                      'Daily, weekly and monthly expense activity',
                    ),
                    const SizedBox(height: 10),
                    _buildExpenseGraphCard(
                      colors: colors,
                      expenses: effectiveExpenses,
                      expenseColor: expenseColor,
                    ),
                    const SizedBox(height: 12),
                    WeeklyExpenseSummaryCard(
                      viewMonth: widget.viewMonth,
                      expenses: effectiveExpenses,
                      accentColor: expenseColor,
                      onPreviousMonth: () => widget.onChangeMonth(-1),
                      onNextMonth: () => widget.onChangeMonth(1),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Today',
                            value: _formatAmount(dayExpense),
                            color: expenseColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Avg Daily',
                            value: _formatAmount(averageExpense),
                            color: colors.accentCyan,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CompactStatCard(
                            label: 'Predicted Month',
                            value: _formatAmount(predictedExpense),
                            color: colors.warning,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _buildSectionTitle(
                      colors,
                      'Category Breakdowns',
                      '${DateFormat('MMMM yyyy').format(widget.viewMonth)} income & expense categories',
                    ),
                    const SizedBox(height: 10),
                    _buildCategoryBreakdownCard(
                      title: 'Expense Categories',
                      emptyText: 'No expense categories recorded this month.',
                      entries: expenseCategoryBreakdown
                          .map(
                            (e) => _CategorySlice(
                              name: (e['CATEG_NAME'] ?? '').toString(),
                              amount:
                                  (e['AMOUNT'] as num?)?.toDouble() ?? 0.0,
                              percentage:
                                  (e['PERCENTAGE'] as num?)?.toDouble() ?? 0.0,
                            ),
                          )
                          .toList(),
                      accentColor: expenseColor,
                      colors: colors,
                    ),
                    const SizedBox(height: 10),
                    _buildCategoryBreakdownCard(
                      title: 'Income Categories',
                      emptyText: 'No income categories recorded this month.',
                      entries: _computeIncomeBreakdown(
                        monthIncomeList,
                        monthIncome,
                      ),
                      accentColor: incomeColor,
                      colors: colors,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSectionTitle(
                            colors,
                            'Account-wise Balances',
                            'Opening + Income - Expenses',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              widget.onNavigateAndRefresh(const AccountsPage()),
                          icon: const Icon(Icons.settings_outlined, size: 16),
                          label: const Text('Manage'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (accounts.isEmpty)
                      FintechCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No accounts created yet. Tap Manage to add Cash, Bank, or Wallet accounts.',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: accounts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final acc = accounts[index];
                          return FintechCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${acc.name} (${acc.type})',
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Open ${_formatAmount(acc.openingBalance)} • +${_formatAmount(acc.totalIncome)} • -${_formatAmount(acc.totalExpense)}',
                                        style: TextStyle(
                                          color: colors.textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatAmount(acc.currentBalance),
                                  style: TextStyle(
                                    color: balanceColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 18),
                    _buildSectionTitle(
                      colors,
                      'Transaction History',
                      'Filter income and expenses by date',
                    ),
                    const SizedBox(height: 10),
                    _buildFilteredHistorySection(
                      colors: colors,
                      allIncome: allIncome,
                      allExpenses: effectiveExpenses,
                      incomeColor: incomeColor,
                      expenseColor: expenseColor,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(
    AppThemeColors colors,
    String title,
    String subtitle,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          subtitle,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyComparisonCard({
    required AppThemeColors colors,
    required double monthIncome,
    required double monthExpenses,
    required Color incomeColor,
    required Color expenseColor,
    required Color balanceColor,
  }) {
    final double maxVal = math.max(monthIncome, monthExpenses);
    final double incRatio = maxVal > 0 ? (monthIncome / maxVal) : 0.0;
    final double expRatio = maxVal > 0 ? (monthExpenses / maxVal) : 0.0;
    final double diff = monthIncome - monthExpenses;

    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous Month',
                onPressed: () => widget.onChangeMonth(-1),
                icon: Icon(Icons.chevron_left_rounded, color: colors.textPrimary),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(widget.viewMonth),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next Month',
                onPressed: () => widget.onChangeMonth(1),
                icon:
                    Icon(Icons.chevron_right_rounded, color: colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ComparisonBarRow(
            label: 'Income',
            amount: _formatAmount(monthIncome),
            ratio: incRatio,
            color: incomeColor,
          ),
          const SizedBox(height: 10),
          _ComparisonBarRow(
            label: 'Expenses',
            amount: _formatAmount(monthExpenses),
            ratio: expRatio,
            color: expenseColor,
          ),
          const SizedBox(height: 10),
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Monthly Net Difference',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatAmount(diff),
                    style: TextStyle(
                      color: balanceColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseGraphCard({
    required AppThemeColors colors,
    required List<ExpenseModel> expenses,
    required Color expenseColor,
  }) {
    final bars = _buildGraphBars(expenses);
    final double maxY = bars.fold<double>(
      100.0,
      (m, b) => b.value > m ? b.value : m,
    );

    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _SegmentChip(
                label: 'Daily',
                selected: _granularity == _GraphGranularity.daily,
                onTap: () =>
                    setState(() => _granularity = _GraphGranularity.daily),
              ),
              const SizedBox(width: 8),
              _SegmentChip(
                label: 'Weekly',
                selected: _granularity == _GraphGranularity.weekly,
                onTap: () =>
                    setState(() => _granularity = _GraphGranularity.weekly),
              ),
              const SizedBox(width: 8),
              _SegmentChip(
                label: 'Monthly',
                selected: _granularity == _GraphGranularity.monthly,
                onTap: () =>
                    setState(() => _granularity = _GraphGranularity.monthly),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: BarChart(
              BarChartData(
                maxY: maxY * 1.15,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colors.border,
                    strokeWidth: 1,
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
                      reservedSize: 44,
                      getTitlesWidget: (val, _) => Text(
                        _compactAmount(val),
                        style: TextStyle(
                          color: colors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= bars.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            bars[idx].label,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(
                  bars.length,
                  (i) => BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: bars[i].value,
                        width: _granularity == _GraphGranularity.weekly ? 22 : 14,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                        color: expenseColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_GraphBarPoint> _buildGraphBars(List<ExpenseModel> expenses) {
    final now = DateTime.now();
    switch (_granularity) {
      case _GraphGranularity.daily:
        final List<_GraphBarPoint> pts = [];
        for (int i = 6; i >= 0; i--) {
          final day = DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: i));
          final key = _dbFmt.format(day);
          final sum = expenses
              .where((e) => e.val3.trim() == key)
              .fold<double>(0.0, (s, e) => s + (double.tryParse(e.val2) ?? 0));
          pts.add(_GraphBarPoint(DateFormat('dd').format(day), sum));
        }
        return pts;
      case _GraphGranularity.weekly:
        final sums = [0.0, 0.0, 0.0, 0.0, 0.0];
        for (final e in expenses) {
          final parsed = _parseDate(e.val3);
          if (parsed == null) continue;
          if (parsed.year == widget.viewMonth.year &&
              parsed.month == widget.viewMonth.month) {
            final weekIdx = ((parsed.day - 1) ~/ 7).clamp(0, 4);
            sums[weekIdx] += double.tryParse(e.val2) ?? 0.0;
          }
        }
        return [
          for (int i = 0; i < 5; i++) _GraphBarPoint('W${i + 1}', sums[i]),
        ];
      case _GraphGranularity.monthly:
        final List<_GraphBarPoint> pts = [];
        for (int i = 5; i >= 0; i--) {
          final m = DateTime(widget.viewMonth.year, widget.viewMonth.month - i, 1);
          final abbr = DateFormat('MMM').format(m);
          final yr = DateFormat('yyyy').format(m);
          final sum = expenses.where((e) {
            final d = e.val3.trim();
            return d.length >= 11 &&
                d.substring(0, 3) == abbr &&
                d.substring(7, 11) == yr;
          }).fold<double>(0.0, (s, e) => s + (double.tryParse(e.val2) ?? 0));
          pts.add(_GraphBarPoint(abbr, sum));
        }
        return pts;
    }
  }

  List<_CategorySlice> _computeIncomeBreakdown(
    List<IncomeModel> items,
    double total,
  ) {
    final Map<String, double> grouped = {};
    for (final item in items) {
      grouped[item.category] = (grouped[item.category] ?? 0.0) + item.amount;
    }
    final slices = grouped.entries
        .map(
          (e) => _CategorySlice(
            name: e.key,
            amount: e.value,
            percentage: total > 0 ? (e.value / total) * 100 : 0.0,
          ),
        )
        .toList();
    slices.sort((a, b) => b.amount.compareTo(a.amount));
    return slices;
  }

  Widget _buildCategoryBreakdownCard({
    required String title,
    required String emptyText,
    required List<_CategorySlice> entries,
    required Color accentColor,
    required AppThemeColors colors,
  }) {
    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Text(
              emptyText,
              style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
            )
          else
            ...entries.take(6).map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${_formatAmount(entry.amount)} (${entry.percentage.toStringAsFixed(0)}%)',
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (entry.percentage / 100).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: colors.border,
                            color: accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildFilteredHistorySection({
    required AppThemeColors colors,
    required List<IncomeModel> allIncome,
    required List<ExpenseModel> allExpenses,
    required Color incomeColor,
    required Color expenseColor,
  }) {
    final List<_OverviewTx> combined = [];

    if (_typeFilter != _HistoryTypeFilter.expense) {
      for (final inc in allIncome) {
        final d = _parseDate(inc.date);
        if (d != null && _matchesDateFilter(d)) {
          combined.add(
            _OverviewTx(
              isIncome: true,
              title: inc.title,
              subtitle: inc.accountName.isNotEmpty
                  ? '${inc.category} • ${inc.accountName}'
                  : inc.category,
              dateStr: inc.date,
              amount: inc.amount,
              sortDate: d,
              sortId: inc.id,
            ),
          );
        }
      }
    }

    if (_typeFilter != _HistoryTypeFilter.income) {
      for (final exp in allExpenses) {
        final d = _parseDate(exp.val3);
        if (d != null && _matchesDateFilter(d)) {
          final title =
              exp.title.trim().isNotEmpty ? exp.title.trim() : exp.val5;
          combined.add(
            _OverviewTx(
              isIncome: false,
              title: title,
              subtitle: exp.accountName.isNotEmpty
                  ? '${exp.val5} • ${exp.accountName}'
                  : exp.val5,
              dateStr: exp.val3,
              amount: double.tryParse(exp.val2) ?? 0.0,
              sortDate: d,
              sortId: int.tryParse(exp.val1) ?? 0,
            ),
          );
        }
      }
    }

    combined.sort((a, b) {
      final cmp = b.sortDate.compareTo(a.sortDate);
      if (cmp != 0) return cmp;
      return b.sortId.compareTo(a.sortId);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _SegmentChip(
              label: 'All',
              selected: _typeFilter == _HistoryTypeFilter.all,
              onTap: () => setState(() => _typeFilter = _HistoryTypeFilter.all),
            ),
            const SizedBox(width: 8),
            _SegmentChip(
              label: 'Income',
              selected: _typeFilter == _HistoryTypeFilter.income,
              onTap: () =>
                  setState(() => _typeFilter = _HistoryTypeFilter.income),
            ),
            const SizedBox(width: 8),
            _SegmentChip(
              label: 'Expenses',
              selected: _typeFilter == _HistoryTypeFilter.expense,
              onTap: () =>
                  setState(() => _typeFilter = _HistoryTypeFilter.expense),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _SegmentChip(
              label: 'Month',
              selected: _dateFilter == _HistoryDateFilter.month,
              onTap: () =>
                  setState(() => _dateFilter = _HistoryDateFilter.month),
            ),
            const SizedBox(width: 8),
            _SegmentChip(
              label: DateFormat('dd MMM').format(_selectedDay),
              selected: _dateFilter == _HistoryDateFilter.day,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDay,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _selectedDay = picked;
                    _dateFilter = _HistoryDateFilter.day;
                  });
                } else {
                  setState(() => _dateFilter = _HistoryDateFilter.day);
                }
              },
            ),
            const SizedBox(width: 8),
            _SegmentChip(
              label: 'Range',
              selected: _dateFilter == _HistoryDateFilter.range,
              onTap: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  initialDateRange: DateTimeRange(
                    start: _rangeStart,
                    end: _rangeEnd,
                  ),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _rangeStart = picked.start;
                    _rangeEnd = picked.end;
                    _dateFilter = _HistoryDateFilter.range;
                  });
                } else {
                  setState(() => _dateFilter = _HistoryDateFilter.range);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (combined.isEmpty)
          const EmptyStateCard(
            icon: Icons.receipt_long_rounded,
            title: 'No Transactions Found',
            subtitle: 'Try another date filter or transaction type.',
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: combined.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final tx = combined[index];
              final color = tx.isIncome ? incomeColor : expenseColor;
              return FintechCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: color.withValues(alpha: 0.14),
                      child: Icon(
                        tx.isIncome
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        color: color,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tx.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${tx.subtitle} • ${tx.dateStr}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${tx.isIncome ? '+' : '-'}${_formatAmount(tx.amount)}',
                      style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  bool _matchesDateFilter(DateTime d) {
    final dayOnly = DateTime(d.year, d.month, d.day);
    switch (_dateFilter) {
      case _HistoryDateFilter.month:
        return d.year == widget.viewMonth.year &&
            d.month == widget.viewMonth.month;
      case _HistoryDateFilter.day:
        return d.year == _selectedDay.year &&
            d.month == _selectedDay.month &&
            d.day == _selectedDay.day;
      case _HistoryDateFilter.range:
        final s = DateTime(_rangeStart.year, _rangeStart.month, _rangeStart.day);
        final e = DateTime(_rangeEnd.year, _rangeEnd.month, _rangeEnd.day);
        return !dayOnly.isBefore(s) && !dayOnly.isAfter(e);
    }
  }
}

class _GraphBarPoint {
  final String label;
  final double value;
  const _GraphBarPoint(this.label, this.value);
}

class _CategorySlice {
  final String name;
  final double amount;
  final double percentage;
  const _CategorySlice({
    required this.name,
    required this.amount,
    required this.percentage,
  });
}

class _OverviewTx {
  final bool isIncome;
  final String title;
  final String subtitle;
  final String dateStr;
  final double amount;
  final DateTime sortDate;
  final int sortId;

  const _OverviewTx({
    required this.isIncome,
    required this.title,
    required this.subtitle,
    required this.dateStr,
    required this.amount,
    required this.sortDate,
    required this.sortId,
  });
}

class _CompactStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _CompactStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonBarRow extends StatelessWidget {
  final String label;
  final String amount;
  final double ratio;
  final Color color;

  const _ComparisonBarRow({
    required this.label,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              amount,
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: colors.border,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SegmentChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: Material(
        color: selected ? colors.accent : colors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? colors.onAccent : colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
