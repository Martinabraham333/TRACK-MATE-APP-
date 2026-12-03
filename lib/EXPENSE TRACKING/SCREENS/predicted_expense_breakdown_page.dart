import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/predicted_expense_breakdown.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class PredictedExpenseBreakdownPage extends StatefulWidget {
  final String filterMonth;
  final String filterYear;

  const PredictedExpenseBreakdownPage({
    super.key,
    required this.filterMonth,
    required this.filterYear,
  });

  @override
  State<PredictedExpenseBreakdownPage> createState() =>
      _PredictedExpenseBreakdownPageState();
}

class _PredictedExpenseBreakdownPageState
    extends State<PredictedExpenseBreakdownPage> {
  PredictedExpenseAnalysis? _analysis;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPredictionData();
  }

  Future<void> _loadPredictionData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<ExpenseRepository>();
      final List<ExpenseModel> allExpenses = await repo.fetchExpense();
      final analysis = PredictedExpenseAnalysis.fromExpenses(
        allExpenses: allExpenses,
        filterMonth: widget.filterMonth,
        filterYear: widget.filterYear,
      );
      if (!mounted) return;
      setState(() {
        _analysis = analysis;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load predicted expense history: $e';
        _loading = false;
      });
    }
  }

  String _fmt(double amount) {
    final f = NumberFormat('#,##0.##', 'en_IN');
    return '₹${f.format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          'Predicted Expense History',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: colors.accent))
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(hPad),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.danger),
                        ),
                      ),
                    )
                  : _buildContent(context, _analysis!, hPad),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PredictedExpenseAnalysis data,
    double hPad,
  ) {
    final colors = context.appColors;
    final pastItems = data.pastDays.reversed.toList();

    if (data.actualMonthTotal <= 0 || pastItems.isEmpty) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 28),
        child: FintechCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(
                Icons.auto_graph_rounded,
                size: 38,
                color: colors.textMuted,
              ),
              const SizedBox(height: 10),
              Text(
                'No Predicted Expense History Yet',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No expenses have been recorded for ${data.monthLabel} ${data.yearLabel}.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 28),
      itemCount: pastItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final d = pastItems[index];
        return FintechCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.dayName,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d.dateLabel,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _fmt(d.predictedMonthAsOfDay),
                style: TextStyle(
                  color: colors.warning,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
