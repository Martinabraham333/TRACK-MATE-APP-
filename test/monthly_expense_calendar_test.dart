import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/income_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/monthly_expense_calendar_page.dart';

class _FakeExpenseRepository extends ExpenseRepository {
  final List<ExpenseModel> _items;
  _FakeExpenseRepository(this._items);

  @override
  fetchExpense() async => _items;
}

class _FakeIncomeRepository extends IncomeRepository {
  final List<IncomeModel> _items;
  _FakeIncomeRepository(this._items);

  @override
  Future<List<IncomeModel>> fetchAllIncome() async => _items;
}

void main() {
  testWidgets(
      'MonthlyExpenseCalendarPage shows daily income & expense totals, sheets, and Feb 28',
      (tester) async {
    final expRepo = _FakeExpenseRepository([
      ExpenseModel(
        val1: '1',
        val2: '450',
        val3: 'Dec 04 2026',
        val4: '1',
        val5: 'Food',
        note: 'Lunch',
      ),
      ExpenseModel(
        val1: '2',
        val2: '150',
        val3: 'Dec 04 2026',
        val4: '2',
        val5: 'Transport',
      ),
    ]);
    final incRepo = _FakeIncomeRepository([
      const IncomeModel(
        id: 1,
        title: 'Monthly Salary',
        amount: 5000,
        date: 'Dec 04 2026',
        category: 'Salary',
        description: 'Dec payout',
        createdAt: '2026-12-04T09:00:00',
      ),
    ]);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ExpenseRepository>.value(value: expRepo),
          RepositoryProvider<IncomeRepository>.value(value: incRepo),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ExpenseBloc>(create: (_) => ExpenseBloc(expRepo)),
            BlocProvider<IncomeBloc>(create: (_) => IncomeBloc(incRepo)),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const MonthlyExpenseCalendarPage(
              initialMonth: 'Dec',
              initialYear: '2026',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Monthly Expense Calendar'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Month Total: ₹600.00'), findsOneWidget);
    expect(find.text('+₹5k'), findsOneWidget); // Dec 04 compact income
    expect(find.text('₹600'), findsOneWidget); // Dec 04 compact expense

    // Tap Dec 04 (has both income & expenses)
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Income (₹5,000.00)'), findsOneWidget);
    expect(find.text('Expenses (₹600.00)'), findsOneWidget);
    expect(find.text('Monthly Salary'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);

    // Dismiss sheet
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Tap Dec 05 (no income or expenses)
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('No expenses recorded for this day.'), findsOneWidget);

    // Dismiss sheet
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Navigate to Feb 2026 (28 days) -> no 29
    for (int i = 0; i < 10; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pump();
    }
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('29'), findsNothing);
  });
}
