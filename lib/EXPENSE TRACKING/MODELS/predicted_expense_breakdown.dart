import 'package:intl/intl.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';

enum PredictionPeriodView { daily, weekly, monthly }

enum PredictionTrend { increasing, decreasing, steady }

class PredictedDayPoint {
  final DateTime date;
  final String dateLabel;
  final String dayName;
  final double amount;
  final double cumulativeAmount;
  final double predictedMonthAsOfDay;
  final double predictedDailyRateAsOfDay;
  final bool isPredicted;

  const PredictedDayPoint({
    required this.date,
    required this.dateLabel,
    required this.dayName,
    required this.amount,
    required this.cumulativeAmount,
    required this.predictedMonthAsOfDay,
    required this.predictedDailyRateAsOfDay,
    required this.isPredicted,
  });
}

class PredictedBucketPoint {
  final String label;
  final String subtitle;
  final double actualAmount;
  final double predictedAmount;
  final bool containsPredicted;

  double get totalAmount => actualAmount + predictedAmount;

  const PredictedBucketPoint({
    required this.label,
    required this.subtitle,
    required this.actualAmount,
    required this.predictedAmount,
    required this.containsPredicted,
  });
}

class PredictedExpenseAnalysis {
  final String monthLabel;
  final String yearLabel;
  final double actualMonthTotal;
  final double predictedMonthTotal;
  final double dailyPredictedRate;
  final int elapsedDays;
  final int daysInMonth;
  final double baselineDailyRate;
  final double trendPercentDelta;
  final PredictionTrend trend;
  final bool isCurrentMonth;
  final List<PredictedDayPoint> allMonthDays;
  final List<PredictedDayPoint> upcomingDays;
  final List<PredictedBucketPoint> weeklyBuckets;
  final List<PredictedBucketPoint> monthlyBuckets;

  const PredictedExpenseAnalysis({
    required this.monthLabel,
    required this.yearLabel,
    required this.actualMonthTotal,
    required this.predictedMonthTotal,
    required this.dailyPredictedRate,
    required this.elapsedDays,
    required this.daysInMonth,
    required this.baselineDailyRate,
    required this.trendPercentDelta,
    required this.trend,
    required this.isCurrentMonth,
    required this.allMonthDays,
    required this.upcomingDays,
    required this.weeklyBuckets,
    required this.monthlyBuckets,
  });

  double get upcomingPredictedTotal => upcomingDays.fold<double>(
        0.0,
        (sum, d) => sum + d.amount,
      );

  List<PredictedDayPoint> get pastDays =>
      allMonthDays.where((d) => !d.isPredicted).toList();

  /// Builds the full day-by-day, weekly, and monthly breakdown strictly from
  /// [allExpenses] using the same prediction formula as [calculatingPredictedExpense].
  factory PredictedExpenseAnalysis.fromExpenses({
    required List<ExpenseModel> allExpenses,
    required String filterMonth,
    required String filterYear,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final DateFormat formatter = DateFormat('MMM dd yyyy');

    DateTime selectedMonth;
    try {
      selectedMonth = DateFormat('MMM yyyy').parse('$filterMonth $filterYear');
    } catch (_) {
      selectedMonth = DateTime(now.year, now.month);
    }

    final int daysInMonth =
        DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day;
    final bool isCurrentMonth =
        selectedMonth.year == now.year && selectedMonth.month == now.month;

    final Map<int, double> actualByDay = {};
    final Map<String, double> actualByMonthKey = {};
    double actualMonthTotal = 0.0;
    int maxRecordedDay = isCurrentMonth ? now.day : daysInMonth;

    for (final e in allExpenses) {
      final amount = double.tryParse(e.val2.toString()) ?? 0.0;
      final dateStr = e.val3.toString();
      DateTime? parsed;
      try {
        parsed = formatter.parse(dateStr);
      } catch (_) {}
      if (parsed == null) continue;

      final mKey = DateFormat('yyyy-MM').format(parsed);
      actualByMonthKey[mKey] = (actualByMonthKey[mKey] ?? 0.0) + amount;

      if (parsed.year == selectedMonth.year &&
          parsed.month == selectedMonth.month) {
        actualMonthTotal += amount;
        actualByDay[parsed.day] = (actualByDay[parsed.day] ?? 0.0) + amount;
        if (isCurrentMonth && parsed.day > maxRecordedDay) {
          maxRecordedDay = parsed.day;
        }
      }
    }

    final int elapsedDays = maxRecordedDay < 1 ? 1 : maxRecordedDay;
    final double predictedMonthTotal = (calculatingPredictedExpense(
      allExpenses,
      actualMonthTotal,
      filterMonth,
      filterYear,
    ) as num)
        .toDouble();

    final double dailyRate =
        (isCurrentMonth && actualMonthTotal > 0) ? actualMonthTotal / elapsedDays : 0.0;

    // Build day-by-day series for the selected month
    final List<PredictedDayPoint> allDays = [];
    final List<PredictedDayPoint> upcoming = [];
    double running = 0.0;

    for (int day = 1; day <= daysInMonth; day++) {
      final dt = DateTime(selectedMonth.year, selectedMonth.month, day);
      final bool isPred = isCurrentMonth && day > elapsedDays && actualMonthTotal > 0;
      final double amt = isPred ? dailyRate : (actualByDay[day] ?? 0.0);
      running += amt;

      final double paceAsOfDay = isPred ? dailyRate : (running / day);
      final double predMonthAsOfDay =
          isPred ? predictedMonthTotal : (paceAsOfDay * daysInMonth);

      final point = PredictedDayPoint(
        date: dt,
        dateLabel: DateFormat('MMM dd, yyyy').format(dt),
        dayName: DateFormat('EEEE').format(dt),
        amount: amt,
        cumulativeAmount: running,
        predictedMonthAsOfDay: predMonthAsOfDay,
        predictedDailyRateAsOfDay: paceAsOfDay,
        isPredicted: isPred,
      );
      allDays.add(point);
      if (isPred) {
        upcoming.add(point);
      }
    }

    // Build weekly buckets (7-day chunks within the month)
    final List<PredictedBucketPoint> weeks = [];
    for (int start = 1; start <= daysInMonth; start += 7) {
      final int end = (start + 6) > daysInMonth ? daysInMonth : (start + 6);
      double actualSum = 0.0;
      double predSum = 0.0;
      bool hasPred = false;
      for (int d = start; d <= end; d++) {
        final item = allDays[d - 1];
        if (item.isPredicted) {
          predSum += item.amount;
          hasPred = true;
        } else {
          actualSum += item.amount;
        }
      }
      weeks.add(
        PredictedBucketPoint(
          label: 'Wk ${weeks.length + 1}',
          subtitle: '$filterMonth $start–$end',
          actualAmount: actualSum,
          predictedAmount: predSum,
          containsPredicted: hasPred,
        ),
      );
    }

    // Build 6-month historical + current predicted comparison
    final List<PredictedBucketPoint> months = [];
    for (int offset = 5; offset >= 0; offset--) {
      final mDate = DateTime(selectedMonth.year, selectedMonth.month - offset, 1);
      final mKey = DateFormat('yyyy-MM').format(mDate);
      final mActual = actualByMonthKey[mKey] ?? 0.0;
      final bool isTargetCurrent =
          offset == 0 && isCurrentMonth && actualMonthTotal > 0;
      final double predExtra =
          isTargetCurrent ? (predictedMonthTotal - actualMonthTotal).clamp(0.0, double.infinity) : 0.0;
      months.add(
        PredictedBucketPoint(
          label: DateFormat('MMM').format(mDate),
          subtitle: DateFormat('MMM yyyy').format(mDate),
          actualAmount: mActual,
          predictedAmount: predExtra,
          containsPredicted: isTargetCurrent && predExtra > 0,
        ),
      );
    }

    // Trend vs prior month's daily average (or first half of elapsed days if no prior month)
    double baselineDaily = 0.0;
    final prevMonth = DateTime(selectedMonth.year, selectedMonth.month - 1, 1);
    final prevKey = DateFormat('yyyy-MM').format(prevMonth);
    final prevTotal = actualByMonthKey[prevKey] ?? 0.0;
    if (prevTotal > 0) {
      final prevDays = DateTime(prevMonth.year, prevMonth.month + 1, 0).day;
      baselineDaily = prevTotal / prevDays;
    } else if (elapsedDays >= 4 && actualMonthTotal > 0) {
      final half = elapsedDays ~/ 2;
      double firstHalf = 0.0;
      for (int d = 1; d <= half; d++) {
        firstHalf += actualByDay[d] ?? 0.0;
      }
      baselineDaily = firstHalf / half;
    }

    PredictionTrend trend = PredictionTrend.steady;
    double pctDelta = 0.0;
    if (baselineDaily > 0 && dailyRate > 0) {
      pctDelta = ((dailyRate - baselineDaily) / baselineDaily) * 100;
      if (pctDelta > 2.0) {
        trend = PredictionTrend.increasing;
      } else if (pctDelta < -2.0) {
        trend = PredictionTrend.decreasing;
      }
    }

    return PredictedExpenseAnalysis(
      monthLabel: filterMonth,
      yearLabel: filterYear,
      actualMonthTotal: actualMonthTotal,
      predictedMonthTotal: predictedMonthTotal,
      dailyPredictedRate: dailyRate,
      elapsedDays: elapsedDays,
      daysInMonth: daysInMonth,
      baselineDailyRate: baselineDaily,
      trendPercentDelta: pctDelta,
      trend: trend,
      isCurrentMonth: isCurrentMonth,
      allMonthDays: allDays,
      upcomingDays: upcoming,
      weeklyBuckets: weeks,
      monthlyBuckets: months,
    );
  }
}
