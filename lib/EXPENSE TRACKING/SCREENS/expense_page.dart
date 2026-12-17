import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/calculatorWidget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_appbar.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

enum _ExpenseDateFilterMode { month, year, day }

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

  dynamic monthVar;
  dynamic yearVar;
  dynamic categoryId;
  dynamic expenseId;
  _ExpenseDateFilterMode _dateFilterMode = _ExpenseDateFilterMode.month;
  late DateTime _viewMonth;
  late int _selectedYear;
  late DateTime _selectedDay;
  Set<String> _selectedCategoryFilters = {};
  bool _syncBudgetOnNextLoad = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _viewMonth = DateTime(now.year, now.month, 1);
    _selectedYear = now.year;
    _selectedDay = DateTime(now.year, now.month, now.day);
    monthVar = DateFormat('MMM').format(now);
    yearVar = DateFormat('yyyy').format(now);
    context.read<ExpenseBloc>().add(
          ExpenseEvent.filterExpense(
            monthVar,
            yearVar,
            false,
          ),
        );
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
            return const SizedBox(
              height: 180,
              child: AppShimmerList(showHeaderCard: false, itemCount: 2),
            );
          },
        );
      },
    );
  }

  void _applyDateFilter() {
    switch (_dateFilterMode) {
      case _ExpenseDateFilterMode.month:
        monthVar = DateFormat('MMM').format(_viewMonth);
        yearVar = DateFormat('yyyy').format(_viewMonth);
        context.read<ExpenseBloc>().add(
              ExpenseEvent.filterExpense(monthVar, yearVar, false),
            );
        break;
      case _ExpenseDateFilterMode.year:
        monthVar = 'Jan';
        yearVar = _selectedYear.toString();
        context.read<ExpenseBloc>().add(
              ExpenseEvent.filterExpenseByRange(
                DateTime(_selectedYear, 1, 1),
                DateTime(_selectedYear, 12, 31),
              ),
            );
        break;
      case _ExpenseDateFilterMode.day:
        final formattedDate = DateFormat('MMM dd yyyy').format(_selectedDay);
        context.read<ExpenseBloc>().add(
              ExpenseEvent.filterExpenseByDate(formattedDate),
            );
        break;
    }
  }

  Future<Set<String>?> _openMultiCategoryPopup(
    BuildContext parentCtx,
    List<String> availableCategories,
    Set<String> currentSelected,
  ) async {
    final Set<String> temp = Set<String>.from(currentSelected);
    return showDialog<Set<String>>(
      context: parentCtx,
      builder: (dialogCtx) {
        final colors = dialogCtx.appColors;
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.surface,
              title: Text(
                'Select Categories',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: availableCategories.isEmpty
                    ? Text(
                        'No categories available.',
                        style: TextStyle(color: colors.textSecondary),
                      )
                    : ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 300),
                        child: ListView(
                          shrinkWrap: true,
                          children: availableCategories.map((cat) {
                            final checked = temp.contains(cat);
                            return CheckboxListTile(
                              value: checked,
                              activeColor: colors.accent,
                              title: Text(
                                cat,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 14,
                                ),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              dense: true,
                              onChanged: (val) {
                                setDialogState(() {
                                  if (val == true) {
                                    temp.add(cat);
                                  } else {
                                    temp.remove(cat);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setDialogState(() => temp.clear());
                  },
                  child: const Text('Clear'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogCtx, temp),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                  ),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openFilterPopup(List<String> availableCategories) async {
    final colors = context.appColors;
    _ExpenseDateFilterMode draftMode = _dateFilterMode;
    DateTime draftMonth = _viewMonth;
    int draftYear = _selectedYear;
    DateTime draftDay = _selectedDay;
    Set<String> draftCategories = Set<String>.from(_selectedCategoryFilters);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final String draftPeriodLabel = switch (draftMode) {
              _ExpenseDateFilterMode.month =>
                DateFormat('MMMM yyyy').format(draftMonth),
              _ExpenseDateFilterMode.year => draftYear.toString(),
              _ExpenseDateFilterMode.day =>
                DateFormat('dd MMM yyyy').format(draftDay),
            };
            final String categoryButtonLabel = draftCategories.isEmpty
                ? 'All Categories'
                : draftCategories.join(', ');

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SheetHeader(
                      title: 'Filter Expenses',
                      subtitle: 'Select date and categories',
                    ),
                    Text(
                      'Date',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _ExpenseFilterChip(
                          label: 'Year',
                          selected: draftMode == _ExpenseDateFilterMode.year,
                          onTap: () => setSheetState(
                            () => draftMode = _ExpenseDateFilterMode.year,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ExpenseFilterChip(
                          label: 'Month',
                          selected: draftMode == _ExpenseDateFilterMode.month,
                          onTap: () => setSheetState(
                            () => draftMode = _ExpenseDateFilterMode.month,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ExpenseFilterChip(
                          label: 'Day',
                          selected: draftMode == _ExpenseDateFilterMode.day,
                          onTap: () => setSheetState(
                            () => draftMode = _ExpenseDateFilterMode.day,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              setSheetState(() {
                                if (draftMode == _ExpenseDateFilterMode.month) {
                                  draftMonth = DateTime(
                                    draftMonth.year,
                                    draftMonth.month - 1,
                                    1,
                                  );
                                } else if (draftMode ==
                                    _ExpenseDateFilterMode.year) {
                                  draftYear -= 1;
                                } else {
                                  draftDay = draftDay.subtract(
                                    const Duration(days: 1),
                                  );
                                }
                              });
                            },
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              color: colors.textPrimary,
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: draftMode == _ExpenseDateFilterMode.day
                                  ? () async {
                                      final picked = await showDatePicker(
                                        context: sheetCtx,
                                        initialDate: draftDay,
                                        firstDate: DateTime(2000),
                                        lastDate: DateTime(2100),
                                      );
                                      if (picked != null) {
                                        setSheetState(() => draftDay = picked);
                                      }
                                    }
                                  : null,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  draftPeriodLabel,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              setSheetState(() {
                                if (draftMode == _ExpenseDateFilterMode.month) {
                                  draftMonth = DateTime(
                                    draftMonth.year,
                                    draftMonth.month + 1,
                                    1,
                                  );
                                } else if (draftMode ==
                                    _ExpenseDateFilterMode.year) {
                                  draftYear += 1;
                                } else {
                                  draftDay = draftDay.add(
                                    const Duration(days: 1),
                                  );
                                }
                              });
                            },
                            icon: Icon(
                              Icons.chevron_right_rounded,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Category',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final res = await _openMultiCategoryPopup(
                          sheetCtx,
                          availableCategories,
                          draftCategories,
                        );
                        if (res != null) {
                          setSheetState(() => draftCategories = res);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: colors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.category_outlined,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                categoryButtonLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              final now = DateTime.now();
                              setState(() {
                                _dateFilterMode = _ExpenseDateFilterMode.month;
                                _viewMonth = DateTime(now.year, now.month, 1);
                                _selectedYear = now.year;
                                _selectedDay =
                                    DateTime(now.year, now.month, now.day);
                                _selectedCategoryFilters = {};
                              });
                              _applyDateFilter();
                              Navigator.pop(sheetCtx);
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Reset'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _dateFilterMode = draftMode;
                                _viewMonth = draftMonth;
                                _selectedYear = draftYear;
                                _selectedDay = draftDay;
                                _selectedCategoryFilters = draftCategories;
                              });
                              _applyDateFilter();
                              Navigator.pop(sheetCtx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.accent,
                              foregroundColor: colors.onAccent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Apply Filter',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final colors = context.appColors;

    return BlocListener<ExpenseBloc, ExpenseState>(
      listener: (context, state) {
        state.whenOrNull(
          loaded: (msg, _, __, ___, ____, _____, ______, _______, ________) {
            _titleController.clear();
            _categoryController.clear();
            _dateController.clear();
            _expenseController.clear();
            _noteController.clear();
            if (_syncBudgetOnNextLoad) {
              _syncBudgetOnNextLoad = false;
              context.read<BudgetBloc>().add(const BudgetEvent.fetchBudget());
            }
            final m = msg.toString().trim();
            if (m.isNotEmpty) {
              showActionSnackBar(context, m);
            }
          },
          error: (msg) {
            showActionSnackBar(context, msg.toString(), isError: true);
          },
        );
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
                        loading: () => const AppShimmerList(),
                        error: (msg) => EmptyStateCard(
                          icon: Icons.error_outline_rounded,
                          title: "Unable to Load Expenses",
                          subtitle: msg.toString(),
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
                          loading: () => const AppShimmerList(),
                          error: (msg) => EmptyStateCard(
                            icon: Icons.error_outline_rounded,
                            title: "Unable to Load Expenses",
                            subtitle: msg.toString(),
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
            subtitle: "Record spending with category, date, and optional note",
          ),
          CustomTextField(
            readonly: true,
            controller: _categoryController,
            hintText: "Select Category",
            widthSize: double.infinity,
            icon: Icons.category_outlined,
            ontap: () {
              final catState = context.read<CategoryBloc>().state;
              if (catState is Loaded) {
                showCategoryPickerSheet(
                  context: context,
                  title: "Select Category",
                  dataList: catState.category,
                  selectedCategory: _categoryController.text,
                  onSelected: (value) {
                    _categoryController.text = value.val2;
                    categoryId = value.val1;
                  },
                );
                return;
              }
              showDialog(
                context: context,
                builder: (context) {
                  return BlocBuilder<CategoryBloc, CategoryState>(
                    builder: (context, state) {
                      if (state is Loaded) {
                        return CustomAlertBox(
                          title: "Select Category",
                          DataList: state.category,
                          selectedCategory: _categoryController.text,
                          ontap: (value) {
                            _categoryController.text = value.val2;
                            categoryId = value.val1;
                          },
                        );
                      } else {
                        return AlertDialog(
                          backgroundColor: colors.surface,
                          content: const SizedBox(
                            height: 120,
                            child: AppShimmerList(
                              showHeaderCard: false,
                              itemCount: 2,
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
              if (_categoryController.text.isEmpty) {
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

    final Set<String> categorySet = expensedataModified
        .map((e) => (e['CATEG_NAME'] ?? '').toString().trim())
        .where((c) => c.isNotEmpty)
        .toSet()
      ..addAll(_selectedCategoryFilters);
    final catState = context.read<CategoryBloc?>()?.state;
    if (catState is Loaded) {
      for (final c in catState.category) {
        final name = c.val2.toString().trim();
        if (name.isNotEmpty) categorySet.add(name);
      }
    }
    final List<String> availableCategories = categorySet.toList()..sort();

    final String query = _searchController.text.trim().toLowerCase();
    final List filteredExpenses = expensedataModified.where((item) {
      final category = (item['CATEG_NAME'] ?? '').toString().trim();
      if (_selectedCategoryFilters.isNotEmpty &&
          !_selectedCategoryFilters.contains(category)) {
        return false;
      }
      if (query.isEmpty) return true;
      final title = (item['TITLE'] ?? '').toString().toLowerCase();
      final note = (item['NOTE'] ?? '').toString().toLowerCase();
      final account = (item['ACCOUNT_NAME'] ?? '').toString().toLowerCase();
      return title.contains(query) ||
          category.toLowerCase().contains(query) ||
          note.contains(query) ||
          account.contains(query);
    }).toList();
    final now = DateTime.now();
    final bool isDefaultMonth =
        _dateFilterMode == _ExpenseDateFilterMode.month &&
            _viewMonth.year == now.year &&
            _viewMonth.month == now.month;
    final bool hasActiveFilter =
        !isDefaultMonth || _selectedCategoryFilters.isNotEmpty;
    final bool showSummaryBar = hasActiveFilter || query.isNotEmpty;
    final double searchedTotal = filteredExpenses.fold<double>(
      0.0,
      (sum, e) =>
          sum + (double.tryParse((e['AMOUNT'] ?? '0').toString()) ?? 0.0),
    );

    final String periodLabel = switch (_dateFilterMode) {
      _ExpenseDateFilterMode.month =>
        DateFormat('MMMM yyyy').format(_viewMonth),
      _ExpenseDateFilterMode.year => _selectedYear.toString(),
      _ExpenseDateFilterMode.day =>
        DateFormat('dd MMM yyyy').format(_selectedDay),
    };

    final List<String> activeParts = [];
    if (!isDefaultMonth) activeParts.add(periodLabel);
    if (_selectedCategoryFilters.isNotEmpty) {
      activeParts.add(_selectedCategoryFilters.join(', '));
    }
    final String filterIndicatorText = query.isNotEmpty
        ? 'Search Total (${filteredExpenses.length})'
        : 'Filtered: ${activeParts.join(' • ')}';

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(width * 0.04, 10, width * 0.04, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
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
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: hasActiveFilter
                            ? colors.accent.withValues(alpha: 0.16)
                            : colors.surface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openFilterPopup(availableCategories),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: hasActiveFilter
                                    ? colors.accent
                                    : colors.border,
                              ),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: hasActiveFilter
                                  ? colors.accent
                                  : colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      if (hasActiveFilter)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (showSummaryBar) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        query.isNotEmpty
                            ? Icons.search_rounded
                            : Icons.filter_alt_rounded,
                        size: 16,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          filterIndicatorText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '₹${NumberFormat('#,##0.00', 'en_IN').format(searchedTotal)}',
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (hasActiveFilter) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () {
                            setState(() {
                              _dateFilterMode = _ExpenseDateFilterMode.month;
                              _viewMonth = DateTime(now.year, now.month, 1);
                              _selectedYear = now.year;
                              _selectedDay =
                                  DateTime(now.year, now.month, now.day);
                              _selectedCategoryFilters = {};
                            });
                            _applyDateFilter();
                          },
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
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
              : RefreshIndicator(
                  color: colors.accent,
                  onRefresh: () async {
                    _applyDateFilter();
                    await Future.delayed(const Duration(milliseconds: 350));
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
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

class _ExpenseFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ExpenseFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: Material(
        color: selected ? colors.accent : colors.background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? colors.onAccent : colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
