import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/budget_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_graphs.dart';

void main() {
  group('BudgetModel & BudgetSummary calculations', () {
    test('handles zero expenses (noSpending) for ₹10,000 budget', () {
      final b = BudgetModel(
        val1: '1',
        val2: '10000',
        val3: 'Dec 01 2026',
        val4: '1',
        val5: 'Food',
        val6: '0',
      );
      expect(b.budgetAmount, 10000.0);
      expect(b.spentAmount, 0.0);
      expect(b.remainingAmount, 10000.0);
      expect(b.overspentAmount, 0.0);
      expect(b.utilizationPercent, 0.0);
      expect(b.status, BudgetStatus.noSpending);
    });

    test('calculates withinBudget, nearLimit (>=80%), and overBudget', () {
      final within = BudgetModel(
        val1: '1',
        val2: '10000',
        val3: 'Dec 01 2026',
        val4: '1',
        val5: 'Food',
        val6: '5000',
      );
      expect(within.remainingAmount, 5000.0);
      expect(within.utilizationPercent, 50.0);
      expect(within.status, BudgetStatus.withinBudget);

      final near = BudgetModel(
        val1: '2',
        val2: '10000',
        val3: 'Dec 01 2026',
        val4: '2',
        val5: 'Travel',
        val6: '8500',
      );
      expect(near.utilizationPercent, 85.0);
      expect(near.status, BudgetStatus.nearLimit);

      final over = BudgetModel(
        val1: '3',
        val2: '10000',
        val3: 'Dec 01 2026',
        val4: '3',
        val5: 'Shopping',
        val6: '12500',
      );
      expect(over.remainingAmount, -2500.0);
      expect(over.overspentAmount, 2500.0);
      expect(over.utilizationPercent, 125.0);
      expect(over.status, BudgetStatus.overBudget);
    });

    test('guards zero budget, negative/invalid values, and empty list', () {
      final zeroBudget = BudgetModel(
        val1: '1',
        val2: '0',
        val3: 'Dec 01 2026',
        val4: '1',
        val5: 'Food',
        val6: '100',
      );
      expect(zeroBudget.utilizationPercent, 0.0);
      expect(zeroBudget.status, BudgetStatus.overBudget);

      final invalid = BudgetModel(
        val1: '2',
        val2: '-50',
        val3: 'Dec 01 2026',
        val4: '2',
        val5: 'Misc',
        val6: 'abc',
      );
      expect(invalid.budgetAmount, 0.0);
      expect(invalid.spentAmount, 0.0);
      expect(invalid.status, BudgetStatus.noSpending);

      final emptySummary = BudgetSummary.fromBudgets([]);
      expect(emptySummary.totalBudget, 0.0);
      expect(emptySummary.totalSpent, 0.0);
      expect(emptySummary.remainingBudget, 0.0);
      expect(emptySummary.utilizationPercent, 0.0);
    });

    test('aggregates multiple categories in BudgetSummary', () {
      final summary = BudgetSummary.fromBudgets([
        BudgetModel(
          val1: '1',
          val2: '10000',
          val3: 'Dec 01 2026',
          val4: '1',
          val5: 'Food',
          val6: '5000',
        ),
        BudgetModel(
          val1: '2',
          val2: '5000',
          val3: 'Dec 01 2026',
          val4: '2',
          val5: 'Transport',
          val6: '2500',
        ),
      ]);
      expect(summary.totalBudget, 15000.0);
      expect(summary.totalSpent, 7500.0);
      expect(summary.remainingBudget, 7500.0);
      expect(summary.utilizationPercent, 50.0);
    });
  });

  group('CustomGraphBudget widget in Light & Dark themes', () {
    testWidgets('renders Near Limit and Over Budget badges in both themes',
        (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Column(
                children: [
                  CustomGraphBudget(
                    title: 'Food',
                    budget: 10000,
                    expense: 8500,
                    deleteOntap: () {},
                    editOntap: () {},
                  ),
                  CustomGraphBudget(
                    title: 'Shopping',
                    budget: 5000,
                    expense: 6200,
                    deleteOntap: () {},
                    editOntap: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Near Limit'), findsOneWidget);
        expect(find.text('Over Budget'), findsOneWidget);
        expect(find.text('Overspent by ₹1200.00'), findsOneWidget);
        expect(find.text('Remaining ₹1500.00'), findsOneWidget);
      }
    });
  });
}
