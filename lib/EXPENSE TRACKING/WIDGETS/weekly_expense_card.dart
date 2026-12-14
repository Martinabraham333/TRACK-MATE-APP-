import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class WeeklyExpenseBucket {
  final int weekNumber;
  final int startDay;
  final int endDay;
  final String monthAbbr;
  final double total;
  final int transactionCount;

  const WeeklyExpenseBucket({
    required this.weekNumber,
    required this.startDay,
    required this.endDay,
    required this.monthAbbr,
    required this.total,
    required this.transactionCount,
  });

  String get dateRangeLabel => startDay == endDay
      ? '$monthAbbr $startDay'
      : '$monthAbbr $startDay–$endDay';
}

List<WeeklyExpenseBucket> computeWeeklyExpensesForMonth(
  List<dynamic> items,
  int year,
  int month,
) {
  final int daysInMonth = DateTime(year, month + 1, 0).day;
  final String monthAbbr = DateFormat('MMM').format(DateTime(year, month, 1));
  final DateFormat fmt = DateFormat('MMM dd yyyy');

  final List<int> starts = [1, 8, 15, 22];
  final List<int> ends = [7, 14, 21, 28];
  if (daysInMonth > 28) {
    starts.add(29);
    ends.add(daysInMonth);
  }

  final List<double> totals = List<double>.filled(starts.length, 0.0);
  final List<int> counts = List<int>.filled(starts.length, 0);

  for (final item in items) {
    String rawDate = '';
    double amount = 0.0;
    if (item is ExpenseModel) {
      rawDate = item.val3.trim();
      amount = double.tryParse(item.val2) ?? 0.0;
    } else if (item is Map) {
      rawDate = (item['DATE'] ?? '').toString().trim();
      amount = double.tryParse((item['AMOUNT'] ?? '0').toString()) ?? 0.0;
    }
    if (rawDate.isEmpty) continue;

    DateTime? parsed;
    try {
      parsed = fmt.parseStrict(rawDate);
    } catch (_) {
      continue;
    }

    if (parsed.year == year && parsed.month == month) {
      final int weekIdx = ((parsed.day - 1) ~/ 7).clamp(0, starts.length - 1);
      totals[weekIdx] += amount;
      counts[weekIdx] += 1;
    }
  }

  return List<WeeklyExpenseBucket>.generate(
    starts.length,
    (i) => WeeklyExpenseBucket(
      weekNumber: i + 1,
      startDay: starts[i],
      endDay: ends[i],
      monthAbbr: monthAbbr,
      total: totals[i],
      transactionCount: counts[i],
    ),
  );
}

class WeeklyExpenseSummaryCard extends StatelessWidget {
  final DateTime viewMonth;
  final List<dynamic> expenses;
  final Color? accentColor;
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;

  const WeeklyExpenseSummaryCard({
    super.key,
    required this.viewMonth,
    required this.expenses,
    this.accentColor,
    this.onPreviousMonth,
    this.onNextMonth,
  });

  String _formatAmount(double amount) {
    return '₹${NumberFormat('#,##0.00', 'en_IN').format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color barColor = accentColor ??
        (isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48));

    final List<WeeklyExpenseBucket> buckets = computeWeeklyExpensesForMonth(
      expenses,
      viewMonth.year,
      viewMonth.month,
    );
    final double monthTotal =
        buckets.fold<double>(0.0, (sum, b) => sum + b.total);
    final double maxWeek = buckets.fold<double>(
      0.0,
      (m, b) => math.max(m, b.total),
    );
    final String monthLabel = DateFormat('MMMM yyyy').format(viewMonth);

    return FintechCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (onPreviousMonth != null)
                IconButton(
                  tooltip: 'Previous Month',
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                  onPressed: onPreviousMonth,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: colors.textPrimary,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: onPreviousMonth != null
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Weekly Expense Total',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      monthLabel,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onNextMonth != null)
                IconButton(
                  tooltip: 'Next Month',
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                  onPressed: onNextMonth,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textPrimary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...buckets.map((bucket) {
            final double ratio =
                maxWeek > 0 ? (bucket.total / maxWeek).clamp(0.0, 1.0) : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Week ${bucket.weekNumber} (${bucket.dateRangeLabel})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _formatAmount(bucket.total),
                            style: TextStyle(
                              color: bucket.total > 0
                                  ? barColor
                                  : colors.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: colors.border,
                      color: barColor,
                    ),
                  ),
                ],
              ),
            );
          }),
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Month Total ($monthLabel)',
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
                constraints: const BoxConstraints(maxWidth: 130),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatAmount(monthTotal),
                    style: TextStyle(
                      color: barColor,
                      fontSize: 14,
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
}
