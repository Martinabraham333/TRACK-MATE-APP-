import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class AccountsPage extends StatefulWidget {
  final bool openAddOnStart;
  const AccountsPage({super.key, this.openAddOnStart = false});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  @override
  void initState() {
    super.initState();
    context.read<AccountBloc>().add(const LoadAccountsEvent());
    if (widget.openAddOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openAccountEditorSheet(context);
      });
    }
  }

  String _formatAmount(double amount) {
    final formatted = NumberFormat('#,##0.00', 'en_IN').format(amount.abs());
    return amount < 0 ? '-₹$formatted' : '₹$formatted';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    final incomeColor =
        isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);
    final expenseColor =
        isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
    final balanceColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);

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
          'Accounts',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: balanceColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Account',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => openAccountEditorSheet(context),
      ),
      body: BlocConsumer<AccountBloc, AccountState>(
        listener: (context, state) {
          if (state is AccountLoaded && state.message.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.message)));
          } else if (state is AccountError) {
            alertBoxMessage(context, state.message);
            context.read<AccountBloc>().add(const LoadAccountsEvent());
          }
        },
        builder: (context, state) {
          if (state is AccountLoading || state is AccountInitial) {
            return Center(
              child: CircularProgressIndicator(color: balanceColor),
            );
          }
          if (state is! AccountLoaded) {
            return const SizedBox.shrink();
          }

          return SafeArea(
            child: ResponsiveBody(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 88),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: balanceColor.withValues(alpha: 0.35),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            balanceColor.withValues(alpha: 0.14),
                            colors.surface,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: balanceColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.account_balance_rounded,
                              color: balanceColor,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Available Balance',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${state.accounts.length} account${state.accounts.length == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    color: colors.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _formatAmount(state.totalAvailableBalance),
                                style: TextStyle(
                                  color: balanceColor,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.hasUnassignedTransactions) ...[
                      const SizedBox(height: 12),
                      FintechCard(
                        borderColor: colors.warning.withValues(alpha: 0.45),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: colors.warning,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Unassigned Legacy Transactions',
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${state.unassignedIncomeCount} income and ${state.unassignedExpenseCount} expense record(s) were saved before accounts were added.',
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _openAssignLegacyDialog(
                                  context,
                                  state.accounts,
                                ),
                                icon: const Icon(Icons.link_rounded, size: 17),
                                label: const Text('Assign to Account'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (state.accounts.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No Accounts Yet',
                        subtitle:
                            'Tap Add Account to create Cash, Bank Account, Savings, or Wallet accounts.',
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: state.accounts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final acc = state.accounts[index];
                          return FintechCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor:
                                          balanceColor.withValues(alpha: 0.14),
                                      child: Icon(
                                        _iconForAccountType(acc.type),
                                        color: balanceColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            acc.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.textPrimary,
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${acc.type} • ${acc.transactionCount} txn${acc.transactionCount == 1 ? '' : 's'}',
                                            style: TextStyle(
                                              color: colors.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 130),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          _formatAmount(acc.currentBalance),
                                          style: TextStyle(
                                            color: balanceColor,
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Divider(color: colors.border, height: 1),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Open: ${_formatAmount(acc.openingBalance)}',
                                        style: TextStyle(
                                          color: colors.textMuted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '+${_formatAmount(acc.totalIncome)}',
                                      style: TextStyle(
                                        color: incomeColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '-${_formatAmount(acc.totalExpense)}',
                                      style: TextStyle(
                                        color: expenseColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: 'Edit Account',
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(4),
                                      onPressed: () => openAccountEditorSheet(
                                        context,
                                        existing: acc,
                                      ),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete Account',
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(4),
                                      onPressed: () => _handleDeleteAccount(
                                        context,
                                        acc,
                                        state.accounts,
                                      ),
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
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleDeleteAccount(
    BuildContext context,
    AccountModel account,
    List<AccountModel> allAccounts,
  ) async {
    if (account.transactionCount == 0) {
      final ok = await yes_or_no_alert(
        context,
        'Delete Account',
        'Delete "${account.name}"?',
      );
      if (ok == true && context.mounted) {
        context.read<AccountBloc>().add(DeleteAccountEvent(id: account.id));
      }
      return;
    }

    final otherAccounts =
        allAccounts.where((a) => a.id != account.id).toList();
    if (otherAccounts.isEmpty) {
      alertBoxMessage(
        context,
        'This account has ${account.transactionCount} transaction(s). Create another account first so you can reassign them before deleting.',
      );
      return;
    }

    int selectedTargetId = otherAccounts.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final colors = dialogCtx.appColors;
            return AlertDialog(
              backgroundColor: colors.surface,
              title: Text(
                'Reassign & Delete',
                style: TextStyle(color: colors.textPrimary),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${account.name}" has ${account.transactionCount} transaction(s). Choose an account to move them to before deleting:',
                    style: TextStyle(color: colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedTargetId,
                    dropdownColor: colors.surface,
                    style: TextStyle(color: colors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Move To'),
                    items: otherAccounts
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.name} (${a.type})'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedTargetId = val);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogCtx, true),
                  child: const Text('Reassign & Delete'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && context.mounted) {
      context.read<AccountBloc>().add(
            DeleteAccountEvent(
              id: account.id,
              reassignToAccountId: selectedTargetId,
            ),
          );
    }
  }

  Future<void> _openAssignLegacyDialog(
    BuildContext context,
    List<AccountModel> accounts,
  ) async {
    if (accounts.isEmpty) {
      alertBoxMessage(
        context,
        'Create at least one account first, then assign existing transactions.',
      );
      return;
    }
    int selectedId = accounts.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final colors = dialogCtx.appColors;
            return AlertDialog(
              backgroundColor: colors.surface,
              title: Text(
                'Assign Existing Transactions',
                style: TextStyle(color: colors.textPrimary),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select the account for your previously recorded income and expenses:',
                    style: TextStyle(color: colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedId,
                    dropdownColor: colors.surface,
                    style: TextStyle(color: colors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Account'),
                    items: accounts
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.name} (${a.type})'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedId = val);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogCtx, true),
                  child: const Text('Assign'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && context.mounted) {
      context
          .read<AccountBloc>()
          .add(AssignLegacyTransactionsEvent(selectedId));
    }
  }

  static IconData _iconForAccountType(String type) {
    switch (type) {
      case 'Cash':
        return Icons.payments_rounded;
      case 'Savings Account':
        return Icons.savings_rounded;
      case 'Current Account':
        return Icons.business_center_rounded;
      case 'Bank Account':
        return Icons.account_balance_rounded;
      case 'Wallet':
        return Icons.account_balance_wallet_rounded;
      default:
        return Icons.credit_card_rounded;
    }
  }
}

Future<void> openAccountEditorSheet(
  BuildContext context, {
  AccountModel? existing,
}) async {
  final colors = context.appColors;
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final balanceCtrl = TextEditingController(
    text: existing != null
        ? (existing.openingBalance == existing.openingBalance.roundToDouble()
            ? existing.openingBalance.toInt().toString()
            : existing.openingBalance.toString())
        : '0',
  );
  String selectedType = existing?.type ?? kAccountTypes.first;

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
                    title: existing == null ? 'Add Account' : 'Edit Account',
                    subtitle:
                        'Track cash, bank, savings, wallet, or custom accounts',
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kAccountTypes
                        .map(
                          (type) => ChoiceChip(
                            label: Text(type),
                            selected: selectedType == type,
                            onSelected: (_) {
                              setSheetState(() {
                                selectedType = type;
                                if (nameCtrl.text.trim().isEmpty &&
                                    type != 'Custom Account') {
                                  nameCtrl.text = type;
                                }
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(color: colors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Account Name',
                      hintText: 'e.g., HDFC Savings, Cash Wallet',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: balanceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    style: TextStyle(color: colors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Opening Balance (₹)',
                      hintText: 'e.g., 5000',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      final opening =
                          double.tryParse(balanceCtrl.text.trim()) ?? 0.0;
                      if (name.isEmpty) {
                        alertBoxMessage(
                          context,
                          'Please enter an account name.',
                        );
                        return;
                      }
                      if (existing == null) {
                        context.read<AccountBloc>().add(
                              AddAccountEvent(
                                name: name,
                                type: selectedType,
                                openingBalance: opening,
                              ),
                            );
                      } else {
                        context.read<AccountBloc>().add(
                              UpdateAccountEvent(
                                id: existing.id,
                                name: name,
                                type: selectedType,
                                openingBalance: opening,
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
                      existing == null ? 'Save Account' : 'Update Account',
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
