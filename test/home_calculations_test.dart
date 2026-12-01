import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';

void main() {
  group('Home screen calculation helpers', () {
    test('calculatingAverageExpense uses selected month and year and guards zero', () {
      final expenses = [
        ExpenseModel(
          val1: '1',
          val2: '100',
          val3: 'Nov 01 2025',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '2',
          val2: '200',
          val3: 'Nov 01 2025',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '3',
          val2: '300',
          val3: 'Nov 05 2025',
          val4: '2',
          val5: 'Travel',
        ),
      ];

      // 600 across 2 distinct days in Nov 2025 = 300.0
      expect(calculatingAverageExpense(expenses, 600.0, 'Nov', '2025'), 300.0);
      // Selected month/year with no expenses returns 0.0 instead of NaN
      expect(calculatingAverageExpense(expenses, 0.0, 'Dec', '2025'), 0.0);
      expect(calculatingAverageExpense([], 0.0, 'Nov', '2026'), 0.0);
    });

    test('calculatingPredictedExpense projects current month pace and guards empty/zero', () {
      final now = DateTime.now();
      final currentMonth = DateFormat('MMM').format(now);
      final currentYear = DateFormat('yyyy').format(now);
      final todayStr = DateFormat('MMM dd yyyy').format(now);
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

      final expenses = [
        ExpenseModel(
          val1: '1',
          val2: '150',
          val3: todayStr,
          val4: '1',
          val5: 'Food',
        ),
      ];

      final expected = (150.0 / now.day) * daysInMonth;
      expect(
        calculatingPredictedExpense(expenses, 150.0, currentMonth, currentYear),
        closeTo(expected, 0.001),
      );
      expect(
        calculatingPredictedExpense([], 0.0, currentMonth, currentYear),
        0.0,
      );
      // Past month returns total month expense
      expect(
        calculatingPredictedExpense(expenses, 500.0, 'Jan', '2025'),
        500.0,
      );
    });

    test('calculatingTotalExpensInMonth handles * in category names and zero monthExpense', () {
      final expenses = [
        ExpenseModel(
          val1: '1',
          val2: '250',
          val3: 'Nov 10 2026',
          val4: '1',
          val5: 'Food*Snacks',
        ),
        ExpenseModel(
          val1: '2',
          val2: '750',
          val3: 'Nov 11 2026',
          val4: '2',
          val5: 'Bills',
        ),
      ];

      final result = calculatingTotalExpensInMonth(expenses, 1000.0, 'Nov', '2026');
      expect(result.length, 2);
      expect(result[0]['CATEG_NAME'], 'Bills');
      expect(result[0]['PERCENTAGE'], 75.0);
      expect(result[1]['CATEG_NAME'], 'Food*Snacks');
      expect(result[1]['PERCENTAGE'], 25.0);

      final zeroResult = calculatingTotalExpensInMonth(
        [
          ExpenseModel(
            val1: '1',
            val2: '0',
            val3: 'Nov 10 2026',
            val4: '1',
            val5: 'Food*Snacks',
          ),
        ],
        0.0,
        'Nov',
        '2026',
      );
      expect(zeroResult[0]['PERCENTAGE'], 0.0);
    });
  });
}
