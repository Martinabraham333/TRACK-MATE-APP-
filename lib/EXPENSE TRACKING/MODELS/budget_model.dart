enum BudgetStatus {
  noSpending,
  withinBudget,
  nearLimit,
  overBudget,
}

class BudgetModel {
  final String val1; // BUDGET_ID
  final String val2; // BUDGET_AMOUNT
  final String val3; // DATE
  final String val4; // CATEG_ID
  final String val5; // CATEG_NAME
  final String val6; // CATEG_EXPENSE

  BudgetModel({
    required this.val1,
    required this.val2,
    required this.val3,
    required this.val4,
    required this.val5,
    required this.val6,
  });

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      val1: map['BUDGET_ID'].toString(),
      val2: (map['BUDGET_AMOUNT'] ?? 0).toString(),
      val3: (map['DATE'] ?? '').toString(),
      val4: map['CATEG_ID'].toString(),
      val5: (map['CATEG_NAME'] ?? '').toString(),
      val6: map['CATEG_EXPENSE'] == null ? "0" : map['CATEG_EXPENSE'].toString(),
    );
  }

  static double _safeDouble(String raw) {
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed.isNaN || !parsed.isFinite || parsed < 0) {
      return 0.0;
    }
    return parsed;
  }

  double get budgetAmount => _safeDouble(val2);

  double get spentAmount => _safeDouble(val6);

  double get remainingAmount => budgetAmount - spentAmount;

  double get overspentAmount =>
      spentAmount > budgetAmount ? spentAmount - budgetAmount : 0.0;

  double get utilizationPercent {
    if (budgetAmount <= 0) return 0.0;
    final pct = (spentAmount / budgetAmount) * 100.0;
    if (pct.isNaN || !pct.isFinite) return 0.0;
    return pct;
  }

  BudgetStatus get status {
    if (spentAmount <= 0) return BudgetStatus.noSpending;
    if (budgetAmount <= 0 || spentAmount > budgetAmount) {
      return BudgetStatus.overBudget;
    }
    if (utilizationPercent >= 80.0) return BudgetStatus.nearLimit;
    return BudgetStatus.withinBudget;
  }
}

class BudgetSummary {
  final double totalBudget;
  final double totalSpent;
  final double remainingBudget;
  final double overspentAmount;
  final double utilizationPercent;

  const BudgetSummary({
    required this.totalBudget,
    required this.totalSpent,
    required this.remainingBudget,
    required this.overspentAmount,
    required this.utilizationPercent,
  });

  factory BudgetSummary.fromBudgets(List<BudgetModel> budgets) {
    double totalBudget = 0.0;
    double totalSpent = 0.0;
    for (final item in budgets) {
      totalBudget += item.budgetAmount;
      totalSpent += item.spentAmount;
    }
    final remaining = totalBudget - totalSpent;
    final overspent = totalSpent > totalBudget ? totalSpent - totalBudget : 0.0;
    final utilization =
        totalBudget > 0 ? (totalSpent / totalBudget) * 100.0 : 0.0;
    return BudgetSummary(
      totalBudget: totalBudget,
      totalSpent: totalSpent,
      remainingBudget: remaining,
      overspentAmount: overspent,
      utilizationPercent:
          (utilization.isNaN || !utilization.isFinite) ? 0.0 : utilization,
    );
  }
}
