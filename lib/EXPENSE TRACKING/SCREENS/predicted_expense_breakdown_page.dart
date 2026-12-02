import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/predicted_expense_breakdown.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class PredictedExpenseBreakdownPage extends StatefulWidget {
  final String filterMonth;
  final String filterYear;

  const PredictedExpenseBreakdownPage({
    super.key,
    required this.filterMonth,
    required this.filterYear,
  });

  @override
  State<PredictedExpenseBreakdownPage> createState() =>
      _PredictedExpenseBreakdownPageState();
}

class _PredictedExpenseBreakdownPageState
    extends State<PredictedExpenseBreakdownPage> {
  PredictionPeriodView _view = PredictionPeriodView.daily;
  PredictedExpenseAnalysis? _analysis;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPredictionData();
  }

  Future<void> _loadPredictionData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ExpenseRepository>();
      final List<ExpenseModel> allExpenses = await repo.fetchExpense();
      final analysis = PredictedExpenseAnalysis.fromExpenses(
        allExpenses: allExpenses,
        filterMonth: widget.filterMonth,
        filterYear: widget.filterYear,
      );
      if (!mounted) return;
      setState(() {
        _analysis = analysis;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load predicted expense details: $e';
        _loading = false;
      });
    }
  }

  String _fmt(double amount) {
    final f = NumberFormat('#,##0.##', 'en_IN');
    return '₹${f.format(amount)}';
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
          'Predicted Expense History',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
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
                  : _buildContent(context, _analysis!, hPad),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PredictedExpenseAnalysis data,
    double hPad,
  ) {
    final colors = context.appColors;
    final bool hasPrediction = data.predictedMonthTotal > 0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroSummaryCard(colors, data),
          const SizedBox(height: 16),
          _buildPeriodSegmentedControl(colors),
          const SizedBox(height: 16),
          if (!hasPrediction)
            _buildEmptyPredictionCard(colors, data)
          else ...[
            _buildChartCard(colors, data),
            const SizedBox(height: 16),
            _buildBreakdownListCard(colors, data),
          ],
          const SizedBox(height: 16),
          _buildHowCalculatedCard(colors, data),
        ],
      ),
    );
  }

  Widget _buildHeroSummaryCard(
    AppThemeColors colors,
    PredictedExpenseAnalysis data,
  ) {
    final Color trendColor;
    final IconData trendIcon;
    final String trendLabel;

    switch (data.trend) {
      case PredictionTrend.increasing:
        trendColor = colors.danger;
        trendIcon = Icons.trending_up_rounded;
        trendLabel =
            'Increasing (+${data.trendPercentDelta.abs().toStringAsFixed(1)}%)';
        break;
      case PredictionTrend.decreasing:
        trendColor = colors.accent;
        trendIcon = Icons.trending_down_rounded;
        trendLabel =
            'Decreasing (-${data.trendPercentDelta.abs().toStringAsFixed(1)}%)';
        break;
      case PredictionTrend.steady:
        trendColor = colors.accentCyan;
        trendIcon = Icons.trending_flat_rounded;
        trendLabel = data.dailyPredictedRate > 0 ? 'Steady Pace' : 'No Pace Yet';
        break;
    }

    final String totalLabel;
    final double totalAmount;
    switch (_view) {
      case PredictionPeriodView.daily:
        totalLabel = data.isCurrentMonth
            ? 'Projected Remaining (${data.upcomingDays.length} days)'
            : 'Month Total (${data.monthLabel} ${data.yearLabel})';
        totalAmount = data.isCurrentMonth
            ? data.upcomingPredictedTotal
            : data.actualMonthTotal;
        break;
      case PredictionPeriodView.weekly:
      case PredictionPeriodView.monthly:
        totalLabel = 'Predicted ${data.monthLabel} ${data.yearLabel} Total';
        totalAmount = data.predictedMonthTotal;
        break;
    }

    return FintechCard(
      gradient: colors.heroGradient,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  totalLabel,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: trendColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(trendIcon, size: 15, color: trendColor),
                    const SizedBox(width: 4),
                    Text(
                      trendLabel,
                      style: TextStyle(
                        color: trendColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _fmt(totalAmount),
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MetricChip(
                  label: 'Actual Spent',
                  value: _fmt(data.actualMonthTotal),
                  color: colors.accentCyan,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricChip(
                  label: 'Daily Pace',
                  value: '${_fmt(data.dailyPredictedRate)}/day',
                  color: colors.warning,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodSegmentedControl(AppThemeColors colors) {
    final options = <(PredictionPeriodView, String)>[
      (PredictionPeriodView.daily, 'Daily'),
      (PredictionPeriodView.weekly, 'Weekly'),
      (PredictionPeriodView.monthly, 'Monthly'),
    ];

    return FintechCard(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: options.map((opt) {
          final selected = _view == opt.$1;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _view = opt.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  opt.$2,
                  style: TextStyle(
                    color: selected ? colors.onAccent : colors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildChartCard(
    AppThemeColors colors,
    PredictedExpenseAnalysis data,
  ) {
    final List<FlSpot> actualSpots = [];
    final List<FlSpot> predictedSpots = [];
    final List<String> xLabels = [];

    if (_view == PredictionPeriodView.daily) {
      for (int i = 0; i < data.allMonthDays.length; i++) {
        final d = data.allMonthDays[i];
        xLabels.add('${d.date.day}');
        final y = d.cumulativeAmount;
        if (d.isPredicted) {
          if (predictedSpots.isEmpty && actualSpots.isNotEmpty) {
            predictedSpots.add(actualSpots.last);
          }
          predictedSpots.add(FlSpot(i.toDouble(), y));
        } else {
          actualSpots.add(FlSpot(i.toDouble(), y));
        }
      }
    } else {
      final buckets = _view == PredictionPeriodView.weekly
          ? data.weeklyBuckets
          : data.monthlyBuckets;
      for (int i = 0; i < buckets.length; i++) {
        final b = buckets[i];
        xLabels.add(b.label);
        if (b.containsPredicted) {
          if (predictedSpots.isEmpty && actualSpots.isNotEmpty) {
            predictedSpots.add(actualSpots.last);
          }
          predictedSpots.add(FlSpot(i.toDouble(), b.totalAmount));
        } else {
          actualSpots.add(FlSpot(i.toDouble(), b.actualAmount));
        }
      }
    }

    final allY = [
      ...actualSpots.map((s) => s.y),
      ...predictedSpots.map((s) => s.y),
    ];
    final maxY = allY.isEmpty
        ? 100.0
        : (allY.reduce((a, b) => a > b ? a : b) * 1.15).clamp(10.0, double.infinity);

    return FintechCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _view == PredictionPeriodView.daily
                      ? 'Cumulative Trajectory (${data.monthLabel})'
                      : _view == PredictionPeriodView.weekly
                          ? 'Weekly Expense Trajectory'
                          : '6-Month Actual vs Projected',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _LegendDot(color: colors.accentCyan, label: 'Actual'),
              const SizedBox(width: 14),
              _LegendDot(color: colors.warning, label: 'Predicted', dashed: true),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colors.border.withValues(alpha: 0.6),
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
                      reservedSize: 48,
                      getTitlesWidget: (val, _) => Text(
                        val >= 1000
                            ? '₹${(val / 1000).toStringAsFixed(1)}k'
                            : '₹${val.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: _view == PredictionPeriodView.daily ? 5 : 1,
                      getTitlesWidget: (val, _) {
                        final idx = val.round();
                        if (idx < 0 || idx >= xLabels.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            xLabels[idx],
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 10.5,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  if (actualSpots.isNotEmpty)
                    LineChartBarData(
                      spots: actualSpots,
                      isCurved: true,
                      color: colors.accentCyan,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: _view != PredictionPeriodView.daily,
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colors.accentCyan.withValues(alpha: 0.12),
                      ),
                    ),
                  if (predictedSpots.isNotEmpty)
                    LineChartBarData(
                      spots: predictedSpots,
                      isCurved: true,
                      color: colors.warning,
                      barWidth: 3,
                      dashArray: [6, 4],
                      dotData: FlDotData(
                        show: _view != PredictionPeriodView.daily,
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colors.warning.withValues(alpha: 0.10),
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

  Widget _buildBreakdownListCard(
    AppThemeColors colors,
    PredictedExpenseAnalysis data,
  ) {
    if (_view == PredictionPeriodView.daily) {
      final items = data.isCurrentMonth
          ? data.upcomingDays
          : data.allMonthDays.reversed.toList();
      final title = data.isCurrentMonth
          ? 'Upcoming Days (${items.length})'
          : 'Daily Recorded Breakdown';

      return FintechCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No upcoming days remain in ${data.monthLabel} ${data.yearLabel}.',
                  style: TextStyle(color: colors.textSecondary, fontSize: 13),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => Divider(
                  color: colors.border.withValues(alpha: 0.7),
                  height: 16,
                ),
                itemBuilder: (context, index) {
                  final d = items[index];
                  final badgeColor =
                      d.isPredicted ? colors.warning : colors.accentCyan;
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  d.dayName,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    d.isPredicted ? 'Predicted' : 'Actual',
                                    style: TextStyle(
                                      color: badgeColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${d.dateLabel} • Cumulative ${_fmt(d.cumulativeAmount)}',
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
                        _fmt(d.amount),
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      );
    }

    final buckets = _view == PredictionPeriodView.weekly
        ? data.weeklyBuckets
        : data.monthlyBuckets;
    return FintechCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _view == PredictionPeriodView.weekly
                ? 'Weekly Breakdown'
                : 'Monthly Breakdown',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: buckets.length,
            separatorBuilder: (_, __) => Divider(
              color: colors.border.withValues(alpha: 0.7),
              height: 16,
            ),
            itemBuilder: (context, index) {
              final b = buckets[index];
              final badgeColor =
                  b.containsPredicted ? colors.warning : colors.accentCyan;
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              b.subtitle,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                b.containsPredicted ? 'Includes Predicted' : 'Actual',
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Actual: ${_fmt(b.actualAmount)} • Predicted: ${_fmt(b.predictedAmount)}',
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
                    _fmt(b.totalAmount),
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPredictionCard(
    AppThemeColors colors,
    PredictedExpenseAnalysis data,
  ) {
    return FintechCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            Icons.auto_graph_rounded,
            size: 38,
            color: colors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'No Predicted Expenses Yet',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'No expenses have been recorded for ${data.monthLabel} ${data.yearLabel}. Add an expense to generate your daily spending projection.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHowCalculatedCard(
    AppThemeColors colors,
    PredictedExpenseAnalysis data,
  ) {
    return FintechCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: colors.accentCyan, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How Predictions Are Calculated',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data.isCurrentMonth && data.actualMonthTotal > 0
                      ? 'Your daily predicted rate (${_fmt(data.dailyPredictedRate)}/day) is calculated from your ${data.monthLabel} spending (${_fmt(data.actualMonthTotal)}) divided by ${data.elapsedDays} elapsed days, then projected across the remaining ${data.upcomingDays.length} days of the ${data.daysInMonth}-day month.'
                      : 'Predictions divide your recorded monthly spending by elapsed days in the current month to project upcoming days.',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12.2,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.72),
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
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const _LegendDot({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3.5,
          decoration: BoxDecoration(
            color: dashed ? Colors.transparent : color,
            border: dashed ? Border.all(color: color, width: 1.5) : null,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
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
