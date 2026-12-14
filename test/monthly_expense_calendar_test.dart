import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/monthly_expense_calendar_page.dart';

class _FakeExpenseRepository extends ExpenseRepository {
  final List<ExpenseModel> _items;
  _FakeExpenseRepository(this._items);

  @override
  fetchExpense() async => _items;
}

void main() {
  testWidgets(
      'MonthlyExpenseCalendarPage shows daily expense totals, sheets, and Feb 28',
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

    await tester.pumpWidget(
      RepositoryProvider<ExpenseRepository>.value(
        value: expRepo,
        child: BlocProvider<ExpenseBloc>(
          create: (_) => ExpenseBloc(expRepo),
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
    expect(find.text('₹600'), findsOneWidget);

    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Expenses (₹600.00)'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('No expenses recorded for this day.'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    for (int i = 0; i < 10; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pump();
    }
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('29'), findsNothing);
  });
}
