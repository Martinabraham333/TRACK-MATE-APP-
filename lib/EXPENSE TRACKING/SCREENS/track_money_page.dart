import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/accounts_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/expense_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/income_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/monthly_expense_calendar_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/track_overview_view.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class TrackMoneyPage extends StatefulWidget {
  final int initialTabIndex;
  const TrackMoneyPage({super.key, this.initialTabIndex = 0});

  @override
  State<TrackMoneyPage> createState() => _TrackMoneyPageState();
}

class _TrackMoneyPageState extends State<TrackMoneyPage> {
  late int _selectedIndex;
  late DateTime _viewMonth;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTabIndex.clamp(0, 3);
    final now = DateTime.now();
    _viewMonth = DateTime(now.year, now.month, 1);
    _loadAll();
  }

  String get _monthAbbr => DateFormat('MMM').format(_viewMonth);
  String get _yearStr => DateFormat('yyyy').format(_viewMonth);

  void _loadAll() {
    final todayStr = DateFormat('MMM dd yyyy').format(DateTime.now());
    context.read<AccountBloc?>()?.add(const LoadAccountsEvent());
    context.read<ExpenseBloc>().add(
          ExpenseEvent.fetchExpense(_monthAbbr, _yearStr, todayStr, false),
        );
    context.read<IncomeBloc>().add(
          LoadIncomeEvent(month: _monthAbbr, year: _yearStr),
        );
  }

  void _changeMonth(int delta) {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + delta, 1);
    });
    _loadAll();
  }

  Future<void> _navigateAndRefresh(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted) {
      _loadAll();
    }
  }

  String _formatAmount(double amount) {
    final formatted = NumberFormat('#,##0.00', 'en_IN').format(amount.abs());
    return amount < 0 ? '-₹$formatted' : '₹$formatted';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    final String appBarTitle = switch (_selectedIndex) {
      0 => 'Track Money',
      1 => 'Income',
      2 => 'Expense',
      _ => 'Overview',
    };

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
          appBarTitle,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Accounts',
            onPressed: () => _navigateAndRefresh(const AccountsPage()),
            icon: Icon(
              Icons.account_balance_rounded,
              color: colors.textPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Monthly Calendar',
            onPressed: () => _navigateAndRefresh(
              MonthlyExpenseCalendarPage(
                initialMonth: _monthAbbr,
                initialYear: _yearStr,
              ),
            ),
            icon: Icon(
              Icons.calendar_month_rounded,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: switch (_selectedIndex) {
          0 => _buildHomeTab(context, hPad),
          1 => IncomePage(
              embedded: true,
              initialMonth: _monthAbbr,
              initialYear: _yearStr,
            ),
          2 => const ExpensePage(embedded: true),
          _ => TrackOverviewView(
              viewMonth: _viewMonth,
              onChangeMonth: _changeMonth,
              onNavigateAndRefresh: _navigateAndRefresh,
            ),
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: colors.surface,
        selectedItemColor: colors.accent,
        unselectedItemColor: colors.textMuted,
        selectedLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        onTap: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0 || index == 3) {
            _loadAll();
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.south_west_rounded),
            activeIcon: Icon(Icons.south_west_rounded),
            label: 'Income',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.north_east_rounded),
            activeIcon: Icon(Icons.north_east_rounded),
            label: 'Expense',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights_outlined),
            activeIcon: Icon(Icons.insights_rounded),
            label: 'Overview',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context, double hPad) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final isTablet = AppResponsive.isTablet(width);

    final incomeColor =
        isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);
    final expenseColor =
        isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
    final balanceColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);

    return ResponsiveBody(
      child: BlocBuilder<ExpenseBloc, ExpenseState>(
        builder: (context, expenseState) {
          final double monthExpenses = expenseState.maybeWhen(
            loaded: (_, __, monthExp, ___, ____, _____, ______, _______,
                    ________) =>
                double.tryParse(monthExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double dayExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, dayExp, ____, _____, ______, _______,
                    ________) =>
                double.tryParse(dayExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double averageExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, ____, _____, avgExp, ______, _______,
                    ________) =>
                double.tryParse(avgExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final double predictedExpense = expenseState.maybeWhen(
            loaded: (_, __, ___, ____, _____, ______, predExp, _______,
                    ________) =>
                double.tryParse(predExp.toString()) ?? 0.0,
            orElse: () => 0.0,
          );
          final List expenseList = expenseState.maybeWhen(
            loaded: (_, list, __, ___, ____, _____, ______, _______,
                    ________) =>
                list,
            orElse: () => const [],
          );

          return BlocBuilder<IncomeBloc, IncomeState>(
            builder: (context, incomeState) {
              final double lifetimeIncomeFallback =
                  incomeState is IncomeLoaded ? incomeState.lifetimeTotal : 0.0;
              final List<IncomeModel> allIncome = incomeState is IncomeLoaded
                  ? incomeState.allIncome
                  : const [];

              final accBloc = context.read<AccountBloc?>();
              if (accBloc == null) {
                return _buildHomeContent(
                  context: context,
                  colors: colors,
                  hPad: hPad,
                  isTablet: isTablet,
                  incomeColor: incomeColor,
                  expenseColor: expenseColor,
                  balanceColor: balanceColor,
                  accounts: const [],
                  totalBalance: lifetimeIncomeFallback - monthExpenses,
                  totalIncome: lifetimeIncomeFallback,
                  totalExpenses: monthExpenses,
                  dayExpense: dayExpense,
                  averageExpense: averageExpense,
                  predictedExpense: predictedExpense,
                  hasUnassigned: false,
                  unassignedIncome: 0,
                  unassignedExpense: 0,
                  allIncome: allIncome,
                  expenseList: expenseList,
                );
              }

              return BlocBuilder<AccountBloc, AccountState>(
                builder: (context, accountState) {
                  final accounts = accountState is AccountLoaded
                      ? accountState.accounts
                      : const <AccountModel>[];
                  final totalBalance = accountState is AccountLoaded
                      ? accountState.totalAvailableBalance
                      : 0.0;
                  final totalIncome = accountState is AccountLoaded
                      ? accountState.totalRecordedIncome
                      : lifetimeIncomeFallback;
                  final totalExpenses = accountState is AccountLoaded
                      ? accountState.totalRecordedExpenses
                      : monthExpenses;
                  final hasUnassigned = accountState is AccountLoaded &&
                      accountState.hasUnassignedTransactions;
                  final unassignedIncome = accountState is AccountLoaded
                      ? accountState.unassignedIncomeCount
                      : 0;
                  final unassignedExpense = accountState is AccountLoaded
                      ? accountState.unassignedExpenseCount
                      : 0;

                  return _buildHomeContent(
                    context: context,
                    colors: colors,
                    hPad: hPad,
                    isTablet: isTablet,
                    incomeColor: incomeColor,
                    expenseColor: expenseColor,
                    balanceColor: balanceColor,
                    accounts: accounts,
                    totalBalance: totalBalance,
                    totalIncome: totalIncome,
                    totalExpenses: totalExpenses,
                    dayExpense: dayExpense,
                    averageExpense: averageExpense,
                    predictedExpense: predictedExpense,
                    hasUnassigned: hasUnassigned,
                    unassignedIncome: unassignedIncome,
                    unassignedExpense: unassignedExpense,
                    allIncome: allIncome,
                    expenseList: expenseList,
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHomeContent({
    required BuildContext context,
    required AppThemeColors colors,
    required double hPad,
    required bool isTablet,
    required Color incomeColor,
    required Color expenseColor,
    required Color balanceColor,
    required List<AccountModel> accounts,
    required double totalBalance,
    required double totalIncome,
    required double totalExpenses,
    required double dayExpense,
    required double averageExpense,
    required double predictedExpense,
    required bool hasUnassigned,
    required int unassignedIncome,
    required int unassignedExpense,
    required List<IncomeModel> allIncome,
    required List expenseList,
  }) {
    final balanceCard = _HeroBalanceCard(
      label: 'Total Current Balance',
      subtitle: '${accounts.length} account${accounts.length == 1 ? '' : 's'}',
      amount: _formatAmount(totalBalance),
      color: balanceColor,
    );

    final incomeCard = _HeroSummaryTile(
      label: 'Total Income',
      subtitle: 'All dates',
      amount: _formatAmount(totalIncome),
      icon: Icons.south_west_rounded,
      color: incomeColor,
    );

    final expenseCard = _HeroSummaryTile(
      label: 'Total Expenses',
      subtitle: 'All dates',
      amount: _formatAmount(totalExpenses),
      icon: Icons.north_east_rounded,
      color: expenseColor,
    );

    final recentItems = _buildRecentTransactions(allIncome, expenseList);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          balanceCard,
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: incomeCard),
              const SizedBox(width: 10),
              Expanded(child: expenseCard),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ProminentActionBtn(
                  label: 'Add Income',
                  icon: Icons.add_rounded,
                  color: incomeColor,
                  onTap: () => _navigateAndRefresh(
                    IncomePage(
                      initialMonth: _monthAbbr,
                      initialYear: _yearStr,
                      openAddOnStart: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ProminentActionBtn(
                  label: 'Add Expense',
                  icon: Icons.add_rounded,
                  color: expenseColor,
                  onTap: () => _navigateAndRefresh(
                    const ExpensePage(openAddOnStart: true),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isTablet)
            Row(
              children: [
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Daily Expense',
                    amount: _formatAmount(dayExpense),
                    color: expenseColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Average Daily Expense',
                    amount: _formatAmount(averageExpense),
                    color: colors.accentCyan,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Predicted Expense',
                    amount: _formatAmount(predictedExpense),
                    color: colors.warning,
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Daily Expense',
                    amount: _formatAmount(dayExpense),
                    color: expenseColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Average Daily Expense',
                    amount: _formatAmount(averageExpense),
                    color: colors.accentCyan,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _SmallMetricCard(
              label: 'Predicted Expense',
              amount: _formatAmount(predictedExpense),
              color: colors.warning,
            ),
          ],
          if (hasUnassigned) ...[
            const SizedBox(height: 12),
            FintechCard(
              borderColor: colors.warning.withValues(alpha: 0.45),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: colors.warning, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$unassignedIncome income & $unassignedExpense expense legacy record(s) need an account.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _navigateAndRefresh(const AccountsPage()),
                    child: const Text('Assign'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Account Balances',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _navigateAndRefresh(const AccountsPage()),
                icon: const Icon(Icons.settings_outlined, size: 16),
                label: const Text('Manage'),
              ),
            ],
          ),
          if (accounts.isEmpty)
            FintechCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No accounts created yet. Add Cash, Bank, or Wallet accounts.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _navigateAndRefresh(
                      const AccountsPage(openAddOnStart: true),
                    ),
                    child: const Text('Add'),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: accounts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final acc = accounts[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _navigateAndRefresh(const AccountsPage()),
                    child: Container(
                      width: 158,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: balanceColor.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            acc.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            acc.type,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _formatAmount(acc.currentBalance),
                              style: TextStyle(
                                color: balanceColor,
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
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Recent Transactions',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (recentItems.isEmpty)
            const EmptyStateCard(
              icon: Icons.receipt_long_rounded,
              title: 'No Transactions Yet',
              subtitle:
                  'Tap Add Income or Add Expense above to record your first transaction.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final tx = recentItems[index];
                final txColor = tx.isIncome ? incomeColor : expenseColor;
                return FintechCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: txColor.withValues(alpha: 0.14),
                        child: Icon(
                          tx.isIncome
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          color: txColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tx.accountName.isNotEmpty
                                  ? '${tx.isIncome ? 'Income' : 'Expense'} • ${tx.subtitle} • ${tx.accountName} • ${tx.date}'
                                  : '${tx.isIncome ? 'Income' : 'Expense'} • ${tx.subtitle} • ${tx.date}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 115),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${tx.isIncome ? '+' : '-'}${_formatAmount(tx.amount)}',
                            style: TextStyle(
                              color: txColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  List<_RecentTxItem> _buildRecentTransactions(
    List<IncomeModel> allIncome,
    List expenseList,
  ) {
    final fmt = DateFormat('MMM dd yyyy');
    final List<_RecentTxItem> combined = [];

    for (final inc in allIncome) {
      DateTime? parsed;
      try {
        parsed = fmt.parseStrict(inc.date.trim());
      } catch (_) {}
      combined.add(
        _RecentTxItem(
          isIncome: true,
          title: inc.title,
          subtitle: inc.category,
          accountName: inc.accountName,
          date: inc.date,
          amount: inc.amount,
          sortDate: parsed ?? DateTime(2000),
          sortId: inc.id,
        ),
      );
    }

    for (final exp in expenseList) {
      final dateStr = (exp['DATE'] ?? '').toString().trim();
      DateTime? parsed;
      try {
        parsed = fmt.parseStrict(dateStr);
      } catch (_) {}
      final rawTitle = (exp['TITLE'] ?? '').toString().trim();
      final catName = (exp['CATEG_NAME'] ?? 'Expense').toString();
      combined.add(
        _RecentTxItem(
          isIncome: false,
          title: rawTitle.isNotEmpty ? rawTitle : catName,
          subtitle: catName,
          accountName: (exp['ACCOUNT_NAME'] ?? '').toString().trim(),
          date: dateStr,
          amount: double.tryParse((exp['AMOUNT'] ?? '0').toString()) ?? 0.0,
          sortDate: parsed ?? DateTime(2000),
          sortId: int.tryParse((exp['EXPENSE_ID'] ?? '0').toString()) ?? 0,
        ),
      );
    }

    combined.sort((a, b) {
      final cmp = b.sortDate.compareTo(a.sortDate);
      if (cmp != 0) return cmp;
      return b.sortId.compareTo(a.sortId);
    });
    return combined.take(6).toList();
  }
}

class _RecentTxItem {
  final bool isIncome;
  final String title;
  final String subtitle;
  final String accountName;
  final String date;
  final double amount;
  final DateTime sortDate;
  final int sortId;

  const _RecentTxItem({
    required this.isIncome,
    required this.title,
    required this.subtitle,
    required this.accountName,
    required this.date,
    required this.amount,
    required this.sortDate,
    required this.sortId,
  });
}

class _HeroBalanceCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final String amount;
  final Color color;

  const _HeroBalanceCard({
    required this.label,
    required this.subtitle,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.16), colors.surface],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.account_balance_wallet_rounded,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.textSecondary,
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
                amount,
                style: TextStyle(
                  color: color,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSummaryTile extends StatelessWidget {
  final String label;
  final String subtitle;
  final String amount;
  final IconData icon;
  final Color color;

  const _HeroSummaryTile({
    required this.label,
    required this.subtitle,
    required this.amount,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: colors.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProminentActionBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ProminentActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallMetricCard extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;

  const _SmallMetricCard({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
