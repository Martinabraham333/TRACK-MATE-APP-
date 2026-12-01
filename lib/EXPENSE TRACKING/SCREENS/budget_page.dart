import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/budget_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_graphs.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_appbar.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();

  dynamic categoryId;
  dynamic budgetId;

  @override
  void initState() {
    super.initState();
    BlocProvider.of<BudgetBloc>(context).add(const BudgetEvent.fetchBudget());
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  void _openAddBudgetSheet(
    BuildContext context,
    List<BudgetModel> currentBudgets,
  ) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final Set<String> budgetedCategoryIds =
        currentBudgets.map((b) => b.val4.toString()).toSet();

    budgetId = null;
    categoryId = null;
    _categoryController.clear();
    _budgetController.clear();
    BlocProvider.of<CategoryBloc>(context).add(const FetchCategory());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      builder: (BuildContext sheetContext) {
        return BlocBuilder<CategoryBloc, CategoryState>(
          builder: (context, catState) {
            if (catState is Loaded) {
              final availableCategories = catState.category
                  .where((c) => !budgetedCategoryIds.contains(c.val1.toString()))
                  .toList();

              if (catState.category.isEmpty) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    MediaQuery.of(sheetContext).viewInsets.bottom + 28,
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SheetHeader(title: "Add Budget"),
                      EmptyStateCard(
                        icon: Icons.grid_view_rounded,
                        title: "No Categories Found",
                        subtitle:
                            "Create categories first before assigning monthly budgets.",
                      ),
                    ],
                  ),
                );
              }

              if (availableCategories.isEmpty) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    MediaQuery.of(sheetContext).viewInsets.bottom + 28,
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SheetHeader(title: "Add Budget"),
                      EmptyStateCard(
                        icon: Icons.check_circle_outline_rounded,
                        title: "All Categories Covered",
                        subtitle:
                            "Every category already has a monthly budget configured.",
                      ),
                    ],
                  ),
                );
              }

              return _buildFormFields(
                sheetContext,
                isEdit: false,
                availableCategories: availableCategories,
              );
            } else {
              return SizedBox(
                height: height * 0.25,
                width: width,
                child: Center(
                  child: CircularProgressIndicator(
                    color: colors.accent,
                  ),
                ),
              );
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return BlocListener<BudgetBloc, BudgetState>(
      listener: (context, state) {
        if (state is BudgetLoaded) {
          _categoryController.clear();
          _budgetController.clear();
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        drawer: const DrawerWidget(),
        body: Builder(
          builder: (context) {
            return SafeArea(
              child: Column(
                children: [
                  CustomeAppBar(
                    title: "Budget",
                    menuOntap: () => Scaffold.of(context).openDrawer(),
                  ),
                  Expanded(
                    child: ResponsiveBody(
                      child: BlocBuilder<BudgetBloc, BudgetState>(
                      builder: (context, state) {
                        return state.when(
                          loaded: (msg, BudgetList, monthlyExpense) =>
                              _buildBudgetUi(
                            context,
                            BudgetList,
                            monthlyExpense,
                          ),
                          loading: () => Center(
                            child: CircularProgressIndicator(
                              color: colors.accent,
                            ),
                          ),
                          error: (msg) => EmptyStateCard(
                            icon: Icons.error_outline_rounded,
                            title: "Unable to Load Budgets",
                            subtitle: msg.toString(),
                          ),
                          initial: () => Center(
                            child: CircularProgressIndicator(
                              color: colors.accent,
                            ),
                          ),
                        );
                      },
                    ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        floatingActionButton: BlocBuilder<BudgetBloc, BudgetState>(
          builder: (context, state) {
            if (state is! BudgetLoaded) return const SizedBox.shrink();
            return FloatingActionButton.extended(
              backgroundColor: colors.accent,
              foregroundColor: colors.onAccent,
              elevation: 6,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                "Add Budget",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              onPressed: () => _openAddBudgetSheet(context, state.BudgetList),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFormFields(
    BuildContext context, {
    required bool isEdit,
    required List availableCategories,
  }) {
    final width = MediaQuery.of(context).size.width;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            title: isEdit ? "Edit Budget" : "New Category Budget",
            subtitle: isEdit
                ? "Update the monthly spending limit for this category"
                : "Set a monthly spending limit to track category progress",
          ),
          CustomTextField(
            readonly: true,
            controller: _categoryController,
            hintText: "Select Category",
            widthSize: double.infinity,
            icon: isEdit ? Icons.lock_outline_rounded : Icons.category_outlined,
            ontap: isEdit
                ? null
                : () {
                    showDialog(
                      context: context,
                      builder: (context) {
                        return CustomAlertBox(
                          title: "Select Category",
                          DataList: availableCategories,
                          ontap: (value) {
                            _categoryController.text = value.val2;
                            categoryId = value.val1;
                          },
                        );
                      },
                    );
                  },
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _budgetController,
            hintText: "Enter Budget Amount (₹)",
            widthSize: double.infinity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            icon: Icons.currency_rupee_rounded,
          ),
          const SizedBox(height: 22),
          CustomButton(
            title: isEdit ? 'Update Budget' : 'Save Budget',
            ontap: () {
              if (_categoryController.text.trim().isEmpty ||
                  categoryId == null) {
                alertBoxMessage(context, 'Please select a category.');
                return;
              }
              final parsedAmount =
                  double.tryParse(_budgetController.text.trim());
              if (parsedAmount == null ||
                  !parsedAmount.isFinite ||
                  parsedAmount <= 0) {
                alertBoxMessage(
                  context,
                  'Please enter a valid budget amount greater than 0.',
                );
                return;
              }

              if (!isEdit || budgetId == null) {
                BlocProvider.of<BudgetBloc>(context).add(
                  BudgetEvent.addBudget(
                    parsedAmount,
                    _categoryController.text.trim(),
                    categoryId,
                  ),
                );
              } else {
                BlocProvider.of<BudgetBloc>(context).add(
                  BudgetEvent.updateBudget(
                    parsedAmount,
                    budgetId,
                    categoryId,
                  ),
                );
              }
              budgetId = null;
              Navigator.pop(context);
              _categoryController.clear();
              _budgetController.clear();
            },
            width: width,
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetUi(
    BuildContext context,
    List<BudgetModel> budgetList,
    dynamic monthlyExpense,
  ) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final summary = BudgetSummary.fromBudgets(budgetList);
    final bool isOver = summary.totalSpent > summary.totalBudget &&
        summary.totalBudget > 0;
    final double utilizationRatio = summary.totalBudget > 0
        ? (summary.totalSpent / summary.totalBudget).clamp(0.0, 1.0)
        : 0.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(width * 0.04, 14, width * 0.04, 92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FintechCard(
            gradient: colors.heroGradient,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      "Monthly Budget Overview",
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (isOver ? colors.danger : colors.accent)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        "${summary.utilizationPercent.toStringAsFixed(1)}% utilized",
                        style: TextStyle(
                          color: isOver ? colors.danger : colors.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  "₹${summary.totalBudget.toStringAsFixed(2)}",
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: utilizationRatio,
                    minHeight: 8,
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isOver ? colors.danger : colors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetricTile(
                        label: "Total Spent",
                        value: "₹${summary.totalSpent.toStringAsFixed(2)}",
                        color: isOver ? colors.danger : colors.accentCyan,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryMetricTile(
                        label: isOver ? "Overspent" : "Remaining",
                        value: isOver
                            ? "₹${summary.overspentAmount.toStringAsFixed(2)}"
                            : "₹${summary.remainingBudget.toStringAsFixed(2)}",
                        color: isOver ? colors.danger : colors.accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (budgetList.isEmpty)
            const EmptyStateCard(
              icon: Icons.pie_chart_outline_rounded,
              title: "No Budgets Added",
              subtitle:
                  "Tap Add Budget below to set spending limits for your categories.",
            )
          else ...[
            FintechCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              borderRadius: 16,
              child: Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _LegendPill(color: colors.accent, label: "Within Budget"),
                  _LegendPill(color: colors.warning, label: "Near Limit (80%+)"),
                  _LegendPill(color: colors.danger, label: "Over Budget"),
                  _LegendPill(color: colors.textSecondary, label: "No Spending"),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final item in budgetList)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CustomGraphBudget(
                  title: item.val5.toString(),
                  budget: item.budgetAmount,
                  expense: item.spentAmount,
                  deleteOntap: () async {
                    bool? yesOrNo = await yes_or_no_alert(
                      context,
                      "Delete Budget",
                      "Are you sure you want to remove the budget for ${item.val5}? Your expense records will remain.",
                    );
                    if (yesOrNo == true && context.mounted) {
                      context
                          .read<BudgetBloc>()
                          .add(BudgetEvent.deleteBudget(item.val1));
                    }
                  },
                  editOntap: () {
                    _categoryController.text = item.val5.toString();
                    _budgetController.text = item.val2.toString();
                    budgetId = item.val1;
                    categoryId = item.val4;
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: colors.surface,
                      builder: (BuildContext sheetContext) {
                        return _buildFormFields(
                          sheetContext,
                          isEdit: true,
                          availableCategories: const [],
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.7),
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
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendPill({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
