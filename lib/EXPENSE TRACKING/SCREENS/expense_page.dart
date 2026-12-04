import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/accounts_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/category_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/monthly_expense_calendar_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/calculatorWidget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_appbar.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/month_year_selection.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class ExpensePage extends StatefulWidget {
  final bool openAddOnStart;
  final bool embedded;

  const ExpensePage({
    super.key,
    this.openAddOnStart = false,
    this.embedded = false,
  });

  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _expenseController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _monthController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _dateFilterController = TextEditingController();

  dynamic monthVar;
  dynamic yearVar;
  dynamic categoryId;
  dynamic expenseId;
  int? _selectedAccountId;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  bool _syncBudgetOnNextLoad = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    context.read<ExpenseBloc>().add(
          ExpenseEvent.filterExpense(
            DateFormat('MMM').format(now),
            DateFormat('yyyy').format(now),
            false,
          ),
        );
    _monthController.text = DateFormat('MMMM').format(now);
    _yearController.text = DateFormat('yyyy').format(now);
    monthVar = DateFormat('MMM').format(now);
    yearVar = DateFormat('yyyy').format(now);
    context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
    if (widget.openAddOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openAddExpenseSheet();
        }
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _dateController.dispose();
    _searchController.dispose();
    _expenseController.dispose();
    _noteController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    _dateFilterController.dispose();
    super.dispose();
  }

  String _formatAmount(dynamic value) {
    final parsed = double.tryParse((value ?? '').toString());
    if (parsed == null || parsed.isNaN || !parsed.isFinite) {
      return value?.toString() ?? '0.00';
    }
    return parsed.toStringAsFixed(2);
  }

  void _openAddExpenseSheet() {
    final colors = context.appColors;
    expenseId = null;
    categoryId = null;
    _titleController.clear();
    _categoryController.clear();
    _dateController.clear();
    _expenseController.clear();
    _noteController.clear();
    final accState = context.read<AccountBloc?>()?.state;
    _selectedAccountId =
        accState is AccountLoaded && accState.accounts.isNotEmpty
            ? accState.accounts.first.id
            : null;
    BlocProvider.of<CategoryBloc>(context).add(const FetchCategory());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      builder: (BuildContext sheetContext) {
        return BlocBuilder<CategoryBloc, CategoryState>(
          builder: (context, state) {
            if (state is Loaded) {
              if (state.category.isNotEmpty) {
                _dateController.text =
                    DateFormat('MMM dd yyyy').format(DateTime.now());
                return _buldFormFields(sheetContext, isEdit: false);
              } else {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SheetHeader(
                        title: 'No Categories',
                        subtitle: 'Please add a category before adding expenses.',
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                );
              }
            }
            return SizedBox(
              height: 180,
              child: Center(
                child: CircularProgressIndicator(color: colors.accent),
              ),
            );
          },
        );
      },
    );
  }

  void _resetFilters() {
    final now = DateTime.now();
    BlocProvider.of<ExpenseBloc>(context).add(
      ExpenseEvent.filterExpense(
        DateFormat('MMM').format(now),
        DateFormat('yyyy').format(now),
        false,
      ),
    );
    _monthController.text = DateFormat('MMMM').format(now);
    _yearController.text = DateFormat('yyyy').format(now);
    monthVar = DateFormat('MMM').format(now);
    yearVar = DateFormat('yyyy').format(now);
    _dateFilterController.clear();
    _searchController.clear();
    _rangeStart = null;
    _rangeEnd = null;
    setState(() {});
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: _rangeStart ?? DateTime(now.year, now.month, 1),
        end: _rangeEnd ?? now,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _rangeStart = picked.start;
        _rangeEnd = picked.end;
        _dateFilterController.text =
            '${DateFormat('dd MMM').format(picked.start)} - ${DateFormat('dd MMM yyyy').format(picked.end)}';
      });
      context.read<ExpenseBloc>().add(
            ExpenseEvent.filterExpenseByRange(picked.start, picked.end),
          );
    }
  }

  Future<void> _pickFilterDate() async {
    final colors = context.appColors;
    final baseTheme = Theme.of(context);
    DateTime? selectDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: colors.accent,
              onPrimary: colors.onAccent,
              surface: colors.surface,
              onSurface: colors.textPrimary,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: colors.surface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectDate != null && mounted) {
      final formattedDate = DateFormat('MMM dd yyyy').format(selectDate);
      _dateFilterController.text = formattedDate;
      BlocProvider.of<ExpenseBloc>(context).add(
        ExpenseEvent.filterExpenseByDate(_dateFilterController.text),
      );
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final colors = context.appColors;

    return BlocListener<ExpenseBloc, ExpenseState>(
      listener: (context, state) {
        if (state is ExpenseLoaded) {
          _titleController.clear();
          _categoryController.clear();
          _dateController.clear();
          _expenseController.clear();
          _noteController.clear();
          if (_syncBudgetOnNextLoad) {
            _syncBudgetOnNextLoad = false;
            context.read<BudgetBloc>().add(const BudgetEvent.fetchBudget());
            context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
          }
        }
      },
      child: widget.embedded
          ? Stack(
              children: [
                ResponsiveBody(
                  child: BlocBuilder<ExpenseBloc, ExpenseState>(
                    builder: (context, state) {
                      return state.when(
                        loaded: (
                          msg,
                          ExpensedataModified,
                          monthExp,
                          dayExp,
                          categoryExpense,
                          totalMonthexpense,
                          predictedExpense,
                          eachDayTotalExpense,
                          pdfLoading,
                        ) =>
                            _buildExpenseUi(
                          context,
                          ExpensedataModified,
                          eachDayTotalExpense,
                        ),
                        loading: () => Center(
                          child: CircularProgressIndicator(
                            color: colors.accent,
                          ),
                        ),
                        error: (msg) => Center(
                          child: CircularProgressIndicator(
                            color: colors.accent,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.extended(
                    heroTag: 'expense_add_fab',
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    elevation: 6,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text(
                      "Add Expense",
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: _openAddExpenseSheet,
                  ),
                ),
              ],
            )
          : Scaffold(
        backgroundColor: colors.background,
        drawer: const DrawerWidget(),
        body: Builder(
          builder: (context) {
            return SafeArea(
              child: Column(
                children: [
                  CustomeAppBar(
                    title: "Expense",
                    menuOntap: () => Scaffold.of(context).openDrawer(),
                  ),
                  Expanded(
                    child: ResponsiveBody(
                      child: BlocBuilder<ExpenseBloc, ExpenseState>(
                      builder: (context, state) {
                        return state.when(
                          loaded: (
                            msg,
                            ExpensedataModified,
                            monthExp,
                            dayExp,
                            categoryExpense,
                            totalMonthexpense,
                            predictedExpense,
                            eachDayTotalExpense,
                            pdfLoading,
                          ) =>
                              _buildExpenseUi(
                            context,
                            ExpensedataModified,
                            eachDayTotalExpense,
                          ),
                          loading: () => Center(
                            child: CircularProgressIndicator(
                              color: colors.accent,
                            ),
                          ),
                          error: (msg) => Center(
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
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          elevation: 6,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            "Add Expense",
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          onPressed: _openAddExpenseSheet,
        ),
      ),
    );
  }

  Widget _buldFormFields(BuildContext context, {required bool isEdit}) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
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
            title: isEdit ? "Edit Expense" : "New Expense",
            subtitle: "Record spending with title, account, category, and date",
          ),
          CustomTextField(
            controller: _titleController,
            hintText: "Expense Title (e.g., Lunch, Groceries)",
            widthSize: double.infinity,
            icon: Icons.title_rounded,
          ),
          const SizedBox(height: 14),
          if (context.read<AccountBloc?>() != null) ...[
            BlocBuilder<AccountBloc, AccountState>(
              builder: (ctx, accState) {
                final accounts = accState is AccountLoaded
                    ? accState.accounts
                    : const <AccountModel>[];
                if (_selectedAccountId == null && accounts.isNotEmpty) {
                  _selectedAccountId = accounts.first.id;
                }
                if (accounts.isEmpty) {
                  return OutlinedButton.icon(
                    onPressed: () => openAccountEditorSheet(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Create Account to Pay From'),
                  );
                }
                final validVal = accounts.any(
                  (a) => a.id == _selectedAccountId,
                )
                    ? _selectedAccountId
                    : accounts.first.id;
                _selectedAccountId = validVal;
                return DropdownButtonFormField<int>(
                  initialValue: validVal,
                  dropdownColor: colors.surface,
                  style: TextStyle(color: colors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Account *',
                    prefixIcon: const Icon(
                      Icons.account_balance_wallet_outlined,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Add Account',
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => openAccountEditorSheet(context),
                    ),
                  ),
                  items: accounts
                      .map(
                        (a) => DropdownMenuItem<int>(
                          value: a.id,
                          child: Text(
                            '${a.name} (₹${a.currentBalance.toStringAsFixed(2)})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    _selectedAccountId = val;
                  },
                );
              },
            ),
            const SizedBox(height: 14),
          ],
          CustomTextField(
            readonly: true,
            controller: _categoryController,
            hintText: "Select Category",
            widthSize: double.infinity,
            icon: Icons.category_outlined,
            ontap: () {
              showDialog(
                context: context,
                builder: (context) {
                  return BlocBuilder<CategoryBloc, CategoryState>(
                    builder: (context, state) {
                      if (state is Loaded) {
                        return CustomAlertBox(
                          title: "Select Category",
                          DataList: state.category,
                          ontap: (value) {
                            _categoryController.text = value.val2;
                            categoryId = value.val1;
                          },
                        );
                      } else {
                        return AlertDialog(
                          backgroundColor: colors.surface,
                          content: SizedBox(
                            height: 60,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: colors.accent,
                              ),
                            ),
                          ),
                        );
                      }
                    },
                  );
                },
              );
            },
          ),
          const SizedBox(height: 14),
          CustomDateTextField(
            readonly: true,
            controller: _dateController,
            hintText: "Select Date",
            widthSize: double.infinity,
            ontap: (value) {
              _dateController.text = value;
            },
          ),
          const SizedBox(height: 14),
          CustomTextField(
            readonly: true,
            controller: _expenseController,
            hintText: "Enter Amount (₹)",
            widthSize: double.infinity,
            icon: Icons.calculate_rounded,
            textFieldOnTap: () {
              showDialog(
                context: context,
                builder: (context) {
                  return CalculatorWidget(
                    ontap: (value) {
                      _expenseController.text = value;
                    },
                  );
                },
              );
            },
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _noteController,
            hintText: "Enter Note (Optional)",
            widthSize: double.infinity,
            minLines: 3,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
          ),
          const SizedBox(height: 22),
          CustomButton(
            title: isEdit ? 'Update Expense' : 'Save Expense',
            ontap: () {
              final accBloc = context.read<AccountBloc?>();
              final hasAccounts = accBloc != null &&
                  accBloc.state is AccountLoaded &&
                  (accBloc.state as AccountLoaded).accounts.isNotEmpty;
              if (_titleController.text.trim().isEmpty) {
                alertBoxMessage(context, 'Enter Expense Title ...!');
              } else if (accBloc != null && !hasAccounts) {
                alertBoxMessage(
                  context,
                  'Create an account before adding expenses.',
                );
              } else if (accBloc != null && _selectedAccountId == null) {
                alertBoxMessage(context, 'Select Account ...!');
              } else if (_categoryController.text.isEmpty) {
                alertBoxMessage(context, 'Select Category ...!');
              } else if (_dateController.text.isEmpty) {
                alertBoxMessage(context, 'Select Date ...!');
              } else if (_expenseController.text.isEmpty) {
                alertBoxMessage(context, 'Enter Expense ...!');
              } else {
                if (expenseId == null) {
                  _syncBudgetOnNextLoad = true;
                  BlocProvider.of<ExpenseBloc>(context).add(
                    ExpenseEvent.addExpense(
                      double.tryParse(_expenseController.text),
                      _dateController.text,
                      _categoryController.text,
                      categoryId,
                      _noteController.text.trim(),
                      title: _titleController.text.trim(),
                      accountId: _selectedAccountId,
                    ),
                  );
                  expenseId = null;
                } else {
                  _syncBudgetOnNextLoad = true;
                  BlocProvider.of<ExpenseBloc>(context).add(
                    ExpenseEvent.updateExpense(
                      double.tryParse(_expenseController.text),
                      _dateController.text,
                      expenseId,
                      categoryId,
                      _noteController.text.trim(),
                      title: _titleController.text.trim(),
                      accountId: _selectedAccountId,
                    ),
                  );
                  expenseId = null;
                }

                _titleController.clear();
                _categoryController.clear();
                _dateController.clear();
                _expenseController.clear();
                _noteController.clear();
                Navigator.pop(context);
              }
            },
            width: width,
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseUi(
    BuildContext context,
    List expensedataModified,
    List eachDayTotalExpense,
  ) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final bool isCurrentMonthYear =
        _monthController.text == DateFormat('MMMM').format(DateTime.now()) &&
            _yearController.text == DateFormat('yyyy').format(DateTime.now());

    final String query = _searchController.text.trim().toLowerCase();
    final List filteredExpenses = query.isEmpty
        ? expensedataModified
        : expensedataModified.where((item) {
            final title = (item['TITLE'] ?? '').toString().toLowerCase();
            final category =
                (item['CATEG_NAME'] ?? '').toString().toLowerCase();
            final note = (item['NOTE'] ?? '').toString().toLowerCase();
            return title.contains(query) ||
                category.contains(query) ||
                note.contains(query);
          }).toList();

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(width * 0.04, 10, width * 0.04, 10),
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  final accBloc = context.read<AccountBloc?>();
                  final accState = accBloc?.state;
                  final double lifetimeExpenses = accState is AccountLoaded
                      ? accState.totalRecordedExpenses
                      : filteredExpenses.fold<double>(
                          0.0,
                          (sum, e) =>
                              sum +
                              (double.tryParse((e['AMOUNT'] ?? '0').toString()) ??
                                  0.0),
                        );
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  final expenseColor = isDark
                      ? const Color(0xFFFB7185)
                      : const Color(0xFFE11D48);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: expenseColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.north_east_rounded,
                          color: expenseColor,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Total Recorded Expenses',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '₹${NumberFormat('#,##0.00', 'en_IN').format(lifetimeExpenses)}',
                          style: TextStyle(
                            color: expenseColor,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const CreateCategory(),
                              ),
                            );
                            if (context.mounted) {
                              context
                                  .read<CategoryBloc>()
                                  .add(const FetchCategory());
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.category_outlined,
                                  size: 14,
                                  color: colors.accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Categories',
                                  style: TextStyle(
                                    color: colors.accent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              _dateFilterController.text.isNotEmpty
                  ? Row(
                      children: [
                        RefreshButton(
                          title: "Reset",
                          ontap: _resetFilters,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: expenseFilterTextField(
                            controller: _dateFilterController,
                            hintText: 'Filter By Date',
                            widthSize: double.infinity,
                            readonly: true,
                            textFieldOnTap: _pickFilterDate,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: expenseFilterTextField(
                            controller: _monthController,
                            hintText: 'Month',
                            widthSize: double.infinity,
                            readonly: true,
                            textFieldOnTap: () {
                              showDialog(
                                context: context,
                                builder: (context) {
                                  return Monthselection(
                                    onTap: (value) {
                                      _monthController.text = value[0];
                                      monthVar = value[1];
                                      if (_yearController.text.isEmpty) {
                                        context.read<ExpenseBloc>().add(
                                              ExpenseEvent.filterExpense(
                                                monthVar,
                                                DateFormat('yyyy')
                                                    .format(DateTime.now()),
                                                false,
                                              ),
                                            );
                                      } else {
                                        context.read<ExpenseBloc>().add(
                                              ExpenseEvent.filterExpense(
                                                monthVar,
                                                yearVar,
                                                false,
                                              ),
                                            );
                                      }
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: expenseFilterTextField(
                            controller: _yearController,
                            hintText: 'Year',
                            widthSize: double.infinity,
                            readonly: true,
                            textFieldOnTap: () {
                              showDialog(
                                context: context,
                                builder: (context) {
                                  return Yearselection(
                                    onTap: (value) {
                                      _yearController.text = value.toString();
                                      yearVar = value;
                                      if (_monthController.text.isEmpty) {
                                        context.read<ExpenseBloc>().add(
                                              ExpenseEvent.filterExpense(
                                                DateFormat('MMM')
                                                    .format(DateTime.now()),
                                                yearVar,
                                                false,
                                              ),
                                            );
                                      } else {
                                        context.read<ExpenseBloc>().add(
                                              ExpenseEvent.filterExpense(
                                                monthVar,
                                                yearVar,
                                                false,
                                              ),
                                            );
                                      }
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: isCurrentMonthYear
                              ? expenseFilterTextField(
                                  controller: _dateFilterController,
                                  hintText: 'Day',
                                  widthSize: double.infinity,
                                  readonly: true,
                                  textFieldOnTap: _pickFilterDate,
                                )
                              : RefreshButton(
                                  title: "Reset",
                                  ontap: _resetFilters,
                                ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Custom Date Range',
                          onPressed: _pickRange,
                          icon: Icon(
                            Icons.date_range_rounded,
                            color: colors.accent,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Monthly Calendar',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MonthlyExpenseCalendarPage(
                                  initialMonth: monthVar?.toString(),
                                  initialYear: yearVar?.toString(),
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.calendar_month_rounded,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: colors.accent,
                  decoration: InputDecoration(
                    hintText: "Search by category or note",
                    hintStyle: TextStyle(
                      color: colors.textMuted,
                      fontSize: 14,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: colors.textSecondary,
                              size: 18,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredExpenses.isEmpty
              ? EmptyStateCard(
                  icon: query.isEmpty
                      ? Icons.receipt_long_rounded
                      : Icons.search_off_rounded,
                  title: query.isEmpty
                      ? "No Expenses Recorded"
                      : "No Matching Expenses",
                  subtitle: query.isEmpty
                      ? "Tap Add Expense below to log your first transaction for this period."
                      : "Try a different category name or note keyword.",
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    width * 0.04,
                    4,
                    width * 0.04,
                    92,
                  ),
                  itemCount: filteredExpenses.length,
                  itemBuilder: (context, index) {
                    final item = filteredExpenses[index];
                    final bool showDateHeader = index == 0 ||
                        item['DATE'] != filteredExpenses[index - 1]['DATE'];
                    final String categoryName =
                        (item['CATEG_NAME'] ?? '').toString();
                    final String titleText =
                        (item['TITLE'] ?? '').toString().trim();
                    final String accountName =
                        (item['ACCOUNT_NAME'] ?? '').toString().trim();
                    final String noteText =
                        (item['NOTE'] ?? '').toString().trim();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showDateHeader)
                          Padding(
                            padding: EdgeInsets.only(
                              top: index == 0 ? 4 : 16,
                              bottom: 10,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  "${item['DATE']}",
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.danger.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    "₹${_formatAmount(item['DAY_EXPENSE'])}",
                                    style: TextStyle(
                                      color: colors.danger,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FintechCard(
                            padding: const EdgeInsets.all(14),
                            borderRadius: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CategoryAvatar(
                                      name: categoryName,
                                      size: 42,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            titleText.isNotEmpty
                                                ? titleText
                                                : categoryName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.textPrimary,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            accountName.isNotEmpty
                                                ? '$categoryName • $accountName'
                                                : categoryName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                          if (noteText.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              noteText,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: colors.textSecondary,
                                                fontSize: 12.5,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      "-₹${_formatAmount(item['AMOUNT'])}",
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _ActionIconBtn(
                                      icon: Icons.edit_outlined,
                                      color: colors.accentCyan,
                                      onTap: () {
                                        _titleController.text =
                                            (item['TITLE'] ?? '').toString();
                                        _categoryController.text =
                                            item['CATEG_NAME'].toString();
                                        _dateController.text =
                                            item['DATE'].toString();
                                        _expenseController.text =
                                            item['AMOUNT'].toString();
                                        _noteController.text =
                                            (item['NOTE'] ?? '').toString();
                                        _selectedAccountId =
                                            item['ACCOUNT_ID'] as int?;
                                        categoryId = item['CATEG_ID'];
                                        expenseId = item['EXPENSE_ID'];

                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: colors.surface,
                                          builder: (BuildContext sheetContext) {
                                            return _buldFormFields(
                                              sheetContext,
                                              isEdit: true,
                                            );
                                          },
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 4),
                                    _ActionIconBtn(
                                      icon: Icons.delete_outline_rounded,
                                      color: colors.danger,
                                      onTap: () async {
                                        bool? yesOrNo = await yes_or_no_alert(
                                          context,
                                          "Delete Expense",
                                          "Are you sure you want to delete this expense?",
                                        );
                                        if (yesOrNo == true && context.mounted) {
                                          _syncBudgetOnNextLoad = true;
                                          BlocProvider.of<ExpenseBloc>(context)
                                              .add(
                                            ExpenseEvent.deleteExpense(
                                              item['EXPENSE_ID'],
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ActionIconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionIconBtn({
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
