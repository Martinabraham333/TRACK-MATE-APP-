import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/budget_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class CustomGraphBudget extends StatelessWidget {
  final String title;
  final double budget;
  final double expense;
  final VoidCallback deleteOntap;
  final VoidCallback editOntap;

  const CustomGraphBudget({
    super.key,
    required this.title,
    required this.budget,
    required this.expense,
    required this.deleteOntap,
    required this.editOntap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final double safeBudget = (budget.isNaN || !budget.isFinite || budget < 0)
        ? 0.0
        : budget;
    final double safeExpense =
        (expense.isNaN || !expense.isFinite || expense < 0) ? 0.0 : expense;

    final double ratio = safeBudget > 0 ? (safeExpense / safeBudget) : 0.0;
    final double percentage =
        (ratio * 100).isNaN || !(ratio * 100).isFinite ? 0.0 : ratio * 100;

    final BudgetStatus status;
    if (safeExpense <= 0) {
      status = BudgetStatus.noSpending;
    } else if (safeBudget <= 0 || safeExpense > safeBudget) {
      status = BudgetStatus.overBudget;
    } else if (percentage >= 80.0) {
      status = BudgetStatus.nearLimit;
    } else {
      status = BudgetStatus.withinBudget;
    }

    final String statusLabel;
    final Color statusColor;
    switch (status) {
      case BudgetStatus.noSpending:
        statusLabel = "No Spending";
        statusColor = colors.textSecondary;
        break;
      case BudgetStatus.withinBudget:
        statusLabel = "Within Budget";
        statusColor = colors.accent;
        break;
      case BudgetStatus.nearLimit:
        statusLabel = "Near Limit";
        statusColor = colors.warning;
        break;
      case BudgetStatus.overBudget:
        statusLabel = "Over Budget";
        statusColor = colors.danger;
        break;
    }

    final bool isExceeded = status == BudgetStatus.overBudget;
    final double progressValue = ratio.clamp(0.0, 1.0);
    final double diff = (safeBudget - safeExpense).abs();

    return FintechCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(name: title, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Budget ₹${safeBudget.toStringAsFixed(2)}",
                      style: TextStyle(
                        color: colors.accentCyan,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _BudgetIconBtn(
                icon: Icons.edit_outlined,
                color: colors.accentCyan,
                onTap: editOntap,
              ),
              const SizedBox(width: 6),
              _BudgetIconBtn(
                icon: Icons.delete_outline_rounded,
                color: colors.danger,
                onTap: deleteOntap,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                "${percentage.toStringAsFixed(1)}% used",
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progressValue,
              minHeight: 9,
              backgroundColor: colors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                "Spent: ₹${safeExpense.toStringAsFixed(2)}",
                style: TextStyle(
                  color: isExceeded ? colors.danger : colors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                isExceeded
                    ? "Overspent by ₹${diff.toStringAsFixed(2)}"
                    : "Remaining ₹${diff.toStringAsFixed(2)}",
                style: TextStyle(
                  color: isExceeded ? colors.danger : colors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BudgetIconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _BudgetIconBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, color: color, size: 17),
        ),
      ),
    );
  }
}
