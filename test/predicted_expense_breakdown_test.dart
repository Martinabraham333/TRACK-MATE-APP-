import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/predicted_expense_breakdown.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/predicted_expense_breakdown_page.dart';

class _FakeExpenseRepository extends ExpenseRepository {
  final List<ExpenseModel> _items;
  _FakeExpenseRepository(this._items);

  @override
  fetchExpense() async => _items;
}

void main() {
  group('PredictedExpenseAnalysis', () {
    test('computes daily, weekly, monthly projections & increasing trend', () {
      final now = DateTime(2026, 12, 10);
      final expenses = <ExpenseModel>[
        // Prior month: Nov 2026 total = 3000 -> 100/day
        ExpenseModel(
          val1: '1',
          val2: '3000',
          val3: 'Nov 15 2026',
          val4: '1',
          val5: 'Food',
        ),
        // Current month: Dec 1-10 total = 2000 -> 200/day (increasing vs 100/day)
        ExpenseModel(
          val1: '2',
          val2: '1200',
          val3: 'Dec 02 2026',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '3',
          val2: '800',
          val3: 'Dec 10 2026',
          val4: '2',
          val5: 'Transport',
        ),
      ];

      final analysis = PredictedExpenseAnalysis.fromExpenses(
        allExpenses: expenses,
        filterMonth: 'Dec',
        filterYear: '2026',
        referenceNow: now,
      );

      expect(analysis.actualMonthTotal, closeTo(2000, 0.01));
      expect(analysis.dailyPredictedRate, closeTo(200, 0.01));
      expect(analysis.predictedMonthTotal, closeTo(6200, 0.01)); // 200 * 31
      expect(analysis.upcomingDays.length, 21); // Dec 11..31
      expect(analysis.upcomingDays.first.dateLabel, 'Dec 11, 2026');
      expect(analysis.upcomingDays.first.dayName, 'Friday');
      expect(analysis.trend, PredictionTrend.increasing);
      expect(analysis.weeklyBuckets.length, 5);
      expect(analysis.monthlyBuckets.length, 6);
    });

    test('handles months with zero expenses cleanly', () {
      final analysis = PredictedExpenseAnalysis.fromExpenses(
        allExpenses: const [],
        filterMonth: 'Dec',
        filterYear: '2026',
        referenceNow: DateTime(2026, 12, 10),
      );

      expect(analysis.predictedMonthTotal, 0.0);
      expect(analysis.upcomingDays, isEmpty);
      expect(analysis.trend, PredictionTrend.steady);
    });
  });

  group('PredictedExpenseBreakdownPage UI', () {
    testWidgets('renders chart, daily list, period toggles & explanation',
        (tester) async {
      final now = DateTime.now();
      final monthStr = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ][now.month - 1];
      final dateStr =
          '$monthStr ${now.day.toString().padLeft(2, '0')} ${now.year}';
      final fakeRepo = _FakeExpenseRepository([
        ExpenseModel(
          val1: '1',
          val2: '500',
          val3: dateStr,
          val4: '1',
          val5: 'Food',
        ),
      ]);

      await tester.pumpWidget(
        RepositoryProvider<ExpenseRepository>.value(
          value: fakeRepo,
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: PredictedExpenseBreakdownPage(
              filterMonth: monthStr,
              filterYear: '${now.year}',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Predicted Expense History'), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('How Predictions Are Calculated'), findsOneWidget);

      await tester.tap(find.text('Weekly'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly Breakdown'), findsOneWidget);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(find.text('Monthly Breakdown'), findsOneWidget);
    });
  });
}
