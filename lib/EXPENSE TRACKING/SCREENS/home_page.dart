import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/expense_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/monthly_expense_calendar_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_appbar.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/month_year_selection.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/weekly_expense_card.dart';

class Home_Page extends StatefulWidget {
  const Home_Page({super.key});

  @override
  State<Home_Page> createState() => _Home_PageState();
}

class _Home_PageState extends State<Home_Page> {
  final TextEditingController _monthController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  late String monthVar;
  late String yearVar;
  late String currentMonth;
  late String currentYear;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    monthVar = DateFormat('MMM').format(now);
    yearVar = DateFormat('yyyy').format(now);
    currentMonth = monthVar;
    currentYear = yearVar;
    _monthController.text = DateFormat('MMMM').format(now);
    _yearController.text = yearVar;

    BlocProvider.of<ExpenseBloc>(context).add(
      ExpenseEvent.fetchExpense(
        monthVar,
        yearVar,
        DateFormat('MMM dd yyyy').format(now),
        false,
      ),
    );
  }

  @override
  void dispose() {
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  String _formatAmount(dynamic value) {
    if (value is num) {
      final double d = value.toDouble();
      if (d.isNaN || !d.isFinite) return '0.00';
      return d.toStringAsFixed(2);
    }
    final double? parsed = double.tryParse(value?.toString() ?? '');
    if (parsed == null || parsed.isNaN || !parsed.isFinite) return '0.00';
    return parsed.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.background,
      drawer: const DrawerWidget(),
      body: Builder(
        builder: (context) {
          return SafeArea(
            child: Column(
              children: [
                CustomeAppBar(
                  title: "Home",
                  menuOntap: () => Scaffold.of(context).openDrawer(),
                ),
                Expanded(
                  child: ResponsiveBody(
                    child: BlocBuilder<ExpenseBloc, ExpenseState>(
                    builder: (context, state) {
                      return state.when(
                        loaded: (
                          msg,
                          ExpenseList,
                          monthExp,
                          dayExp,
                          categoryExpense,
                          averageExpense,
                          predictedExpense,
                          eachDayTotalExpenseList,
                          pdfloading,
                        ) =>
                            _homePageUi(
                          context,
                          ExpenseList,
                          monthExp,
                          dayExp,
                          categoryExpense,
                          averageExpense,
                          predictedExpense,
                        ),
                        loading: () => const AppShimmerList(),
                        error: (msg) => EmptyStateCard(
                          icon: Icons.error_outline_rounded,
                          title: "Unable to Load Overview",
                          subtitle: msg.toString(),
                        ),
                      );
                    },
                  ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _homePageUi(
    BuildContext context,
    List expenseList,
    dynamic monthExp,
    dynamic dayExp,
    List categoryExpense,
    dynamic averageExpense,
    dynamic predictedExpense,
  ) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final bool isCurrentMonth =
        monthVar.toString() == currentMonth && yearVar.toString() == currentYear;

    final List recentForSelectedMonth = expenseList.where((item) {
      final dateStr = (item['DATE'] ?? '').toString();
      if (dateStr.length < 11) return false;
      return dateStr.substring(0, 3) == monthVar &&
          dateStr.substring(7, 11) == yearVar;
    }).take(5).toList();

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () async {
        final selectedMonth = _monthController.text.isEmpty
            ? DateFormat('MMM').format(DateTime.now())
            : monthVar.toString();
        final selectedYear = _yearController.text.isEmpty
            ? DateFormat('yyyy').format(DateTime.now())
            : yearVar.toString();
        context.read<ExpenseBloc>().add(
              ExpenseEvent.fetchExpense(
                selectedMonth,
                selectedYear,
                DateFormat('MMM dd yyyy').format(DateTime.now()),
                false,
              ),
            );
        await Future.delayed(const Duration(milliseconds: 350));
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(width * 0.04, 16, width * 0.04, 28),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechCard(
            gradient: colors.heroGradient,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "${_monthController.text} ${_yearController.text} Spend",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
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
                        color: colors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isCurrentMonth
                                ? Icons.bolt_rounded
                                : Icons.history_rounded,
                            color: colors.accent,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isCurrentMonth ? "Live Month" : "Archive",
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "₹${_formatAmount(monthExp)}",
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (isCurrentMonth) ...[
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Daily Expense",
                          value: "₹${_formatAmount(dayExp)}",
                          icon: Icons.today_rounded,
                          tint: colors.accentCyan,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Avg Expense",
                          value: "₹${_formatAmount(averageExpense)}",
                          icon: Icons.show_chart_rounded,
                          tint: colors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Monthly Expense",
                          value: "₹${_formatAmount(monthExp)}",
                          icon: Icons.calendar_month_rounded,
                          tint: colors.accentSecondary,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MonthlyExpenseCalendarPage(
                                  initialMonth: monthVar.toString(),
                                  initialYear: yearVar.toString(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Predicted Expense",
                          value: "₹${_formatAmount(predictedExpense)}",
                          icon: Icons.auto_graph_rounded,
                          tint: colors.warning,
                        ),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Monthly Expense",
                          value: "₹${_formatAmount(monthExp)}",
                          icon: Icons.calendar_month_rounded,
                          tint: colors.accentSecondary,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MonthlyExpenseCalendarPage(
                                  initialMonth: monthVar.toString(),
                                  initialYear: yearVar.toString(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniMetricTile(
                          label: "Average Expense",
                          value: "₹${_formatAmount(averageExpense)}",
                          icon: Icons.show_chart_rounded,
                          tint: colors.accent,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CustomTextField(
                  controller: _monthController,
                  hintText: 'Select Month',
                  widthSize: double.infinity,
                  readonly: true,
                  icon: Icons.calendar_month_rounded,
                  textFieldOnTap: _openMonthPicker,
                  ontap: _openMonthPicker,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CustomTextField(
                  controller: _yearController,
                  hintText: 'Select Year',
                  widthSize: double.infinity,
                  readonly: true,
                  icon: Icons.event_rounded,
                  textFieldOnTap: _openYearPicker,
                  ontap: _openYearPicker,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Builder(
            builder: (context) {
              DateTime selectedMonthDate = DateTime.now();
              try {
                selectedMonthDate =
                    DateFormat('MMM yyyy').parse('$monthVar $yearVar');
              } catch (_) {}
              return WeeklyExpenseSummaryCard(
                viewMonth: selectedMonthDate,
                expenses: expenseList,
              );
            },
          ),
          const SizedBox(height: 20),
          _buildCategorySection(context, categoryExpense),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  "Recent Transactions",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (context, animation, secondaryAnimation) =>
                          const ExpensePage(),
                      transitionDuration: Duration.zero,
                      reverseTransitionDuration: Duration.zero,
                    ),
                  );
                },
                child: Text(
                  recentForSelectedMonth.isEmpty ? "Add expense" : "See all",
                  style: TextStyle(
                    color: colors.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (recentForSelectedMonth.isEmpty)
            FintechCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: colors.accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "No expenses yet",
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "Recent transactions for this month will appear here.",
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            FintechCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  for (int i = 0; i < recentForSelectedMonth.length; i++) ...[
                    _RecentTransactionRow(item: recentForSelectedMonth[i]),
                    if (i < recentForSelectedMonth.length - 1)
                      Divider(
                        color: colors.border,
                        height: 12,
                        thickness: 0.7,
                      ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
      ),
    );
  }

  void _openMonthPicker() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Monthselection(
          onTap: (value) {
            _monthController.text = value[0];
            monthVar = value[1];
            final selectedYear = _yearController.text.isEmpty
                ? DateFormat('yyyy').format(DateTime.now())
                : yearVar.toString();
            BlocProvider.of<ExpenseBloc>(context).add(
              ExpenseEvent.fetchExpense(
                monthVar,
                selectedYear,
                DateFormat('MMM dd yyyy').format(DateTime.now()),
                false,
              ),
            );
          },
        );
      },
    );
  }

  void _openYearPicker() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Yearselection(
          onTap: (value) {
            _yearController.text = value.toString();
            yearVar = value.toString();
            final selectedMonth = _monthController.text.isEmpty
                ? DateFormat('MMM').format(DateTime.now())
                : monthVar.toString();
            BlocProvider.of<ExpenseBloc>(context).add(
              ExpenseEvent.fetchExpense(
                selectedMonth,
                yearVar,
                DateFormat('MMM dd yyyy').format(DateTime.now()),
                false,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCategorySection(BuildContext context, List categoryExpense) {
    final colors = context.appColors;
    final sortedCategoryExpense = List<dynamic>.from(categoryExpense)
      ..sort((a, b) => ((b['AMOUNT'] as num).toDouble())
          .compareTo((a['AMOUNT'] as num).toDouble()));

    if (sortedCategoryExpense.isEmpty) {
      return FintechCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Expense Breakdown",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  "0 categories",
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.border,
                        width: 4,
                      ),
                    ),
                    child: Icon(
                      Icons.pie_chart_outline_rounded,
                      color: colors.accent,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "No expenses yet",
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Add an expense to see your category breakdown.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      );
    }

    return FintechCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "Expense Breakdown",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "${sortedCategoryExpense.length} categories",
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: (MediaQuery.sizeOf(context).width * 0.45).clamp(165.0, 230.0),
            child: PieChart(
              PieChartData(
                sections: _getSections(sortedCategoryExpense),
                centerSpaceRadius: 54,
                sectionsSpace: 3,
                borderData: FlBorderData(show: false),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 14),
          for (var i = 0; i < sortedCategoryExpense.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == sortedCategoryExpense.length - 1 ? 0 : 12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: colorsList[i % colorsList.length],
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sortedCategoryExpense[i]['CATEG_NAME'].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "₹${_formatAmount(sortedCategoryExpense[i]['AMOUNT'])}",
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<PieChartSectionData> _getSections(List data) {
    return [
      for (var i = 0; i < data.length; i++)
        PieChartSectionData(
          value: (data[i]['AMOUNT'] as num).toDouble(),
          color: colorsList[i % colorsList.length],
          showTitle: false,
          radius: 48,
        ),
    ];
  }

  final List<Color> colorsList = const [
    Color(0xFF00C896),
    Color(0xFF38BDF8),
    Color(0xFF6366F1),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFFA855F7),
    Color(0xFFEF4444),
    Color(0xFF14B8A6),
    Color(0xFFF97316),
    Color(0xFF84CC16),
    Color(0xFF06B6D4),
    Color(0xFFEAB308),
    Color(0xFF8B5CF6),
    Color(0xFF10B981),
    Color(0xFF3B82F6),
    Color(0xFFF43F5E),
    Color(0xFF22C55E),
    Color(0xFFFB923C),
    Color(0xFF64748B),
    Color(0xFF2DD4BF),
  ];
}

class _MiniMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;

  const _MiniMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final tile = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: tint, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.textSecondary,
                  size: 16,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: tile,
      ),
    );
  }
}

class _RecentTransactionRow extends StatelessWidget {
  final Map item;

  const _RecentTransactionRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final category = (item['CATEG_NAME'] ?? '').toString();
    final date = (item['DATE'] ?? '').toString();
    final note = (item['NOTE'] ?? '').toString().trim();
    final amountVal = double.tryParse((item['AMOUNT'] ?? '').toString()) ?? 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CategoryAvatar(name: category, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note.isNotEmpty ? "$date • $note" : date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            "-₹${amountVal.toStringAsFixed(2)}",
            style: TextStyle(
              color: colors.danger,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
