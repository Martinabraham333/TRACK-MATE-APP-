import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/accounts_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class IncomePage extends StatefulWidget {
  final String? initialMonth;
  final String? initialYear;
  final bool openAddOnStart;
  final bool embedded;

  const IncomePage({
    super.key,
    this.initialMonth,
    this.initialYear,
    this.openAddOnStart = false,
    this.embedded = false,
  });

  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  late DateTime _viewMonth;
  IncomeFilterMode _filterMode = IncomeFilterMode.month;
  DateTime _selectedDay = DateTime.now();
  DateTime _rangeStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _rangeEnd = DateTime.now();

  @override
  void initState() {
    super.initState();
    _viewMonth = _resolveInitialMonth();
    _loadForViewMonth();
    context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
    if (widget.openAddOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openIncomeEditorSheet();
      });
    }
  }

  DateTime _resolveInitialMonth() {
    final now = DateTime.now();
    if (widget.initialMonth != null && widget.initialYear != null) {
      try {
        final parsed = DateFormat('MMM yyyy')
            .parse('${widget.initialMonth} ${widget.initialYear}');
        return DateTime(parsed.year, parsed.month, 1);
      } catch (_) {}
    }
    return DateTime(now.year, now.month, 1);
  }

  void _loadForViewMonth() {
    context.read<IncomeBloc>().add(
          LoadIncomeEvent(
            month: DateFormat('MMM').format(_viewMonth),
            year: DateFormat('yyyy').format(_viewMonth),
          ),
        );
  }

  void _changeMonth(int delta) {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + delta, 1);
      _filterMode = IncomeFilterMode.month;
    });
    _loadForViewMonth();
  }

  void _changeDay(int delta) {
    setState(() {
      _selectedDay = _selectedDay.add(Duration(days: delta));
      _filterMode = IncomeFilterMode.day;
    });
    context.read<IncomeBloc>().add(FilterIncomeByDayEvent(_selectedDay));
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDay = picked;
        _filterMode = IncomeFilterMode.day;
      });
      context.read<IncomeBloc>().add(FilterIncomeByDayEvent(_selectedDay));
    }
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
    );
    if (picked != null && mounted) {
      setState(() {
        _rangeStart = picked.start;
        _rangeEnd = picked.end;
        _filterMode = IncomeFilterMode.customRange;
      });
      context
          .read<IncomeBloc>()
          .add(FilterIncomeByRangeEvent(_rangeStart, _rangeEnd));
    }
  }

  void _selectFilterMode(IncomeFilterMode mode) {
    setState(() => _filterMode = mode);
    switch (mode) {
      case IncomeFilterMode.month:
        _loadForViewMonth();
        break;
      case IncomeFilterMode.day:
        context.read<IncomeBloc>().add(FilterIncomeByDayEvent(_selectedDay));
        break;
      case IncomeFilterMode.customRange:
        context
            .read<IncomeBloc>()
            .add(FilterIncomeByRangeEvent(_rangeStart, _rangeEnd));
        break;
    }
  }

  String _formatAmount(double amount) {
    return '₹${NumberFormat('#,##0.00', 'en_IN').format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    final body = BlocConsumer<IncomeBloc, IncomeState>(
        listener: (context, state) {
          if (state is IncomeLoaded && state.message.isNotEmpty) {
            context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.message)));
          } else if (state is IncomeError) {
            alertBoxMessage(context, state.message);
          }
        },
        builder: (context, state) {
          if (state is IncomeLoading || state is IncomeInitial) {
            return Center(
              child: CircularProgressIndicator(color: colors.accent),
            );
          }
          if (state is IncomeError) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(hPad),
                child: Text(
                  state.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.danger),
                ),
              ),
            );
          }

          final loaded = state as IncomeLoaded;
          final items = loaded.filteredIncomeList;
          final periodLabel = switch (_filterMode) {
            IncomeFilterMode.month =>
              DateFormat('MMMM yyyy').format(_viewMonth),
            IncomeFilterMode.day =>
              DateFormat('dd MMM yyyy').format(_selectedDay),
            IncomeFilterMode.customRange =>
              '${DateFormat('dd MMM yyyy').format(_rangeStart)} - ${DateFormat('dd MMM yyyy').format(_rangeEnd)}',
          };

          return SafeArea(
            child: ResponsiveBody(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 88),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _FilterModeChip(
                          label: 'Month',
                          selected: _filterMode == IncomeFilterMode.month,
                          onTap: () =>
                              _selectFilterMode(IncomeFilterMode.month),
                        ),
                        const SizedBox(width: 8),
                        _FilterModeChip(
                          label: 'Day',
                          selected: _filterMode == IncomeFilterMode.day,
                          onTap: () => _selectFilterMode(IncomeFilterMode.day),
                        ),
                        const SizedBox(width: 8),
                        _FilterModeChip(
                          label: 'Range',
                          selected:
                              _filterMode == IncomeFilterMode.customRange,
                          onTap: () => _selectFilterMode(
                            IncomeFilterMode.customRange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.savings_outlined,
                            color: colors.accent,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Total Recorded Income (All Dates)',
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            _formatAmount(loaded.lifetimeTotal),
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    FintechCard(
                      gradient: colors.heroGradient,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              if (_filterMode != IncomeFilterMode.customRange)
                                IconButton(
                                  tooltip: _filterMode == IncomeFilterMode.month
                                      ? 'Previous Month'
                                      : 'Previous Day',
                                  onPressed: () =>
                                      _filterMode == IncomeFilterMode.month
                                          ? _changeMonth(-1)
                                          : _changeDay(-1),
                                  icon: Icon(
                                    Icons.chevron_left_rounded,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _filterMode == IncomeFilterMode.day
                                      ? _pickDay
                                      : _filterMode ==
                                              IncomeFilterMode.customRange
                                          ? _pickRange
                                          : null,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                periodLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: colors.textSecondary,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (_filterMode !=
                                                IncomeFilterMode.month) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.edit_calendar_rounded,
                                                size: 14,
                                                color: colors.accent,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _formatAmount(loaded.filteredTotal),
                                            style: TextStyle(
                                              color: colors.accent,
                                              fontSize: 28,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.6,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${items.length} income record${items.length == 1 ? '' : 's'}',
                                          style: TextStyle(
                                            color: colors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_filterMode != IncomeFilterMode.customRange)
                                IconButton(
                                  tooltip: _filterMode == IncomeFilterMode.month
                                      ? 'Next Month'
                                      : 'Next Day',
                                  onPressed: () =>
                                      _filterMode == IncomeFilterMode.month
                                          ? _changeMonth(1)
                                          : _changeDay(1),
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    color: colors.textPrimary,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (items.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No Income Recorded',
                        subtitle:
                            'Tap Add Income to log salary, freelance, business, or gift income for this month.',
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return FintechCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor:
                                      colors.accent.withValues(alpha: 0.14),
                                  child: Icon(
                                    Icons.south_west_rounded,
                                    color: colors.accent,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.accountName.isNotEmpty
                                            ? '${item.category} • ${item.accountName} • ${item.date}'
                                            : '${item.category} • ${item.date}',
                                        style: TextStyle(
                                          color: colors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (item.description.isNotEmpty)
                                        Text(
                                          item.description,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colors.textMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '+${_formatAmount(item.amount)}',
                                      style: TextStyle(
                                        color: colors.accent,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Edit',
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () =>
                                              _openIncomeEditorSheet(
                                            existing: item,
                                          ),
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: 'Delete',
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () async {
                                            final ok = await yes_or_no_alert(
                                              context,
                                              'Delete Income',
                                              'Delete "${item.title}"?',
                                            );
                                            if (ok == true && context.mounted) {
                                              context.read<IncomeBloc>().add(
                                                    DeleteIncomeEvent(item.id),
                                                  );
                                            }
                                          },
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: colors.danger,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          );
        },
    );

    if (widget.embedded) {
      return Stack(
        children: [
          body,
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              heroTag: 'income_add_fab',
              backgroundColor: colors.accent,
              foregroundColor: colors.onAccent,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Add Income',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              onPressed: () => _openIncomeEditorSheet(),
            ),
          ),
        ],
      );
    }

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
          'Income Details',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Income',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => _openIncomeEditorSheet(),
      ),
      body: body,
    );
  }

  Future<void> _openIncomeEditorSheet({IncomeModel? existing}) async {
    final colors = context.appColors;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null
          ? (existing.amount == existing.amount.roundToDouble()
              ? existing.amount.toInt().toString()
              : existing.amount.toString())
          : '',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final dateFmt = DateFormat('MMM dd yyyy');
    DateTime selectedDate = DateTime.now();
    if (existing != null) {
      try {
        selectedDate = dateFmt.parse(existing.date);
      } catch (_) {}
    }
    String selectedCategory = existing?.category ?? kIncomeCategories.first;
    final accountBloc = context.read<AccountBloc?>();
    final List<AccountModel> initialAccounts =
        accountBloc?.state is AccountLoaded
            ? (accountBloc!.state as AccountLoaded).accounts
            : const [];
    int? selectedAccountId = existing?.accountId ??
        (initialAccounts.isNotEmpty ? initialAccounts.first.id : null);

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
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SheetHeader(
                      title: existing == null ? 'Add Income' : 'Edit Income',
                      subtitle: 'Record salary, freelance, business, or other income',
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ['Salary', 'Freelance', 'Business', 'Gift', 'Other']
                          .map((src) => ActionChip(
                                label: Text(src),
                                onPressed: () {
                                  setSheetState(() {
                                    titleCtrl.text = src;
                                    if (kIncomeCategories.contains(src)) {
                                      selectedCategory = src;
                                    }
                                  });
                                },
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Income Title / Source',
                        hintText: 'e.g., Monthly Salary',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: colors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Amount (₹)',
                        hintText: 'e.g., 25000',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (accountBloc != null)
                      BlocBuilder<AccountBloc, AccountState>(
                        bloc: accountBloc,
                        builder: (ctx, accState) {
                          final accounts = accState is AccountLoaded
                              ? accState.accounts
                              : const <AccountModel>[];
                          if (selectedAccountId == null &&
                              accounts.isNotEmpty) {
                            selectedAccountId = accounts.first.id;
                          }
                          if (accounts.isEmpty) {
                            return OutlinedButton.icon(
                              onPressed: () => openAccountEditorSheet(sheetCtx),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text(
                                'Create Account to Receive Income',
                              ),
                            );
                          }
                          final validValue = accounts.any(
                            (a) => a.id == selectedAccountId,
                          )
                              ? selectedAccountId
                              : accounts.first.id;
                          selectedAccountId = validValue;
                          return DropdownButtonFormField<int>(
                            initialValue: validValue,
                            dropdownColor: colors.surface,
                            style: TextStyle(color: colors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Account',
                              suffixIcon: IconButton(
                                tooltip: 'Add Account',
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () =>
                                    openAccountEditorSheet(sheetCtx),
                              ),
                            ),
                            items: accounts
                                .map(
                                  (a) => DropdownMenuItem<int>(
                                    value: a.id,
                                    child: Text(
                                      '${a.name} (${_formatAmount(a.currentBalance)})',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setSheetState(() => selectedAccountId = val);
                              }
                            },
                          );
                        },
                      ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: kIncomeCategories.contains(selectedCategory)
                          ? selectedCategory
                          : 'Other',
                      dropdownColor: colors.surface,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: kIncomeCategories
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => selectedCategory = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: sheetCtx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setSheetState(() => selectedDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                        ),
                        child: Text(
                          dateFmt.format(selectedDate),
                          style: TextStyle(color: colors.textPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        hintText: 'Optional note...',
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: () {
                        final title = titleCtrl.text.trim();
                        final amount =
                            double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                        if (title.isEmpty || amount <= 0) {
                          alertBoxMessage(
                            context,
                            'Please enter a valid income title and amount.',
                          );
                          return;
                        }
                        if (accountBloc != null &&
                            accountBloc.state is AccountLoaded &&
                            (accountBloc.state as AccountLoaded)
                                .accounts
                                .isNotEmpty &&
                            selectedAccountId == null) {
                          alertBoxMessage(
                            context,
                            'Please select an account for this income.',
                          );
                          return;
                        }
                        final dateStr = dateFmt.format(selectedDate);
                        if (existing == null) {
                          context.read<IncomeBloc>().add(
                                AddIncomeEvent(
                                  title: title,
                                  amount: amount,
                                  date: dateStr,
                                  category: selectedCategory,
                                  description: descCtrl.text.trim(),
                                  accountId: selectedAccountId,
                                ),
                              );
                        } else {
                          context.read<IncomeBloc>().add(
                                UpdateIncomeEvent(
                                  id: existing.id,
                                  title: title,
                                  amount: amount,
                                  date: dateStr,
                                  category: selectedCategory,
                                  description: descCtrl.text.trim(),
                                  accountId: selectedAccountId,
                                ),
                              );
                        }
                        Navigator.pop(sheetCtx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accent,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        existing == null ? 'Save Income' : 'Update Income',
                        style: TextStyle(
                          color: colors.onAccent,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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
}

class _FilterModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: Material(
        color: selected ? colors.accent : colors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? colors.onAccent : colors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
