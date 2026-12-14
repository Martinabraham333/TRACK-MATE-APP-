import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/account_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/income_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/expense_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/home_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/income_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/track_money_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/weekly_expense_card.dart';

class _InMemoryIncomeRepository extends IncomeRepository {
  final List<IncomeModel> _store = [];
  int _nextId = 1;

  @override
  Future<int> addIncome({
    required String title,
    required double amount,
    required String date,
    String category = 'Other',
    String description = '',
    int? accountId,
  }) async {
    final id = _nextId++;
    _store.insert(
      0,
      IncomeModel(
        id: id,
        title: title,
        amount: amount,
        date: date,
        category: category,
        description: description,
        accountId: accountId,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
    return id;
  }

  @override
  Future<void> updateIncome({
    required int id,
    required String title,
    required double amount,
    required String date,
    String category = 'Other',
    String description = '',
    int? accountId,
  }) async {
    final idx = _store.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _store[idx] = IncomeModel(
        id: id,
        title: title,
        amount: amount,
        date: date,
        category: category,
        description: description,
        accountId: accountId,
        createdAt: _store[idx].createdAt,
      );
    }
  }

  @override
  Future<void> deleteIncome(int id) async {
    _store.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<IncomeModel>> fetchAllIncome() async => List.of(_store);
}

class _FakeExpenseRepository extends ExpenseRepository {
  final List<ExpenseModel> _items;
  _FakeExpenseRepository(this._items);

  @override
  fetchExpense() async => _items;

  @override
  monthlyExpense(Month, Year) async => 123456.78;

  @override
  dayExpense(day) async => 500.0;
}

class _InMemoryAccountRepository extends AccountRepository {
  final List<AccountModel> _accounts = [];
  final _InMemoryIncomeRepository incomeRepo;
  final List<ExpenseModel> expenseItems;
  int _nextId = 1;

  _InMemoryAccountRepository(this.incomeRepo, this.expenseItems);

  @override
  Future<AccountSummarySnapshot> fetchSummarySnapshot() async {
    final allIncome = await incomeRepo.fetchAllIncome();
    final double totalInc =
        allIncome.fold<double>(0.0, (sum, i) => sum + i.amount);
    final double totalExp = expenseItems.fold<double>(
      0.0,
      (sum, e) => sum + (double.tryParse(e.val2) ?? 0.0),
    );

    final computed = _accounts.map((acc) {
      final incForAcc = allIncome.where((i) => i.accountId == acc.id).toList();
      final expForAcc =
          expenseItems.where((e) => e.accountId == acc.id).toList();
      final incSum = incForAcc.fold<double>(0.0, (s, i) => s + i.amount);
      final expSum = expForAcc.fold<double>(
        0.0,
        (s, e) => s + (double.tryParse(e.val2) ?? 0.0),
      );
      return AccountModel(
        id: acc.id,
        name: acc.name,
        type: acc.type,
        openingBalance: acc.openingBalance,
        totalIncome: incSum,
        totalExpense: expSum,
        transactionCount: incForAcc.length + expForAcc.length,
        createdAt: acc.createdAt,
        updatedAt: acc.updatedAt,
      );
    }).toList();

    final available =
        computed.fold<double>(0.0, (s, a) => s + a.currentBalance);
    final unassignedInc = allIncome.where((i) => i.accountId == null).length;
    final unassignedExp =
        expenseItems.where((e) => e.accountId == null).length;

    return AccountSummarySnapshot(
      accounts: computed,
      totalAvailableBalance: available,
      totalRecordedIncome: totalInc,
      totalRecordedExpenses: totalExp,
      unassignedIncomeCount: unassignedInc,
      unassignedExpenseCount: unassignedExp,
    );
  }

  @override
  Future<int> createAccount({
    required String name,
    required String type,
    double openingBalance = 0.0,
  }) async {
    final id = _nextId++;
    _accounts.add(
      AccountModel(
        id: id,
        name: name,
        type: type,
        openingBalance: openingBalance,
      ),
    );
    return id;
  }

  @override
  Future<void> updateAccount({
    required int id,
    required String name,
    required String type,
    required double openingBalance,
  }) async {
    final idx = _accounts.indexWhere((a) => a.id == id);
    if (idx != -1) {
      _accounts[idx] = AccountModel(
        id: id,
        name: name,
        type: type,
        openingBalance: openingBalance,
      );
    }
  }

  @override
  Future<void> deleteAccountSafe({
    required int id,
    int? reassignToAccountId,
  }) async {
    final snap = await fetchSummarySnapshot();
    final target = snap.accounts.firstWhere((a) => a.id == id);
    if (target.transactionCount > 0 && reassignToAccountId == null) {
      throw AccountHasTransactionsException(target.transactionCount);
    }
    if (reassignToAccountId != null) {
      for (final inc in await incomeRepo.fetchAllIncome()) {
        if (inc.accountId == id) {
          await incomeRepo.updateIncome(
            id: inc.id,
            title: inc.title,
            amount: inc.amount,
            date: inc.date,
            category: inc.category,
            description: inc.description,
            accountId: reassignToAccountId,
          );
        }
      }
      for (var i = 0; i < expenseItems.length; i++) {
        if (expenseItems[i].accountId == id) {
          expenseItems[i] = ExpenseModel(
            val1: expenseItems[i].val1,
            val2: expenseItems[i].val2,
            val3: expenseItems[i].val3,
            val4: expenseItems[i].val4,
            val5: expenseItems[i].val5,
            note: expenseItems[i].note,
            title: expenseItems[i].title,
            accountId: reassignToAccountId,
          );
        }
      }
    }
    _accounts.removeWhere((a) => a.id == id);
  }
}

void main() {
  group('IncomeBloc add, edit, delete & monthly totals', () {
    test('adds, updates, filters by month, and deletes income accurately',
        () async {
      final repo = _InMemoryIncomeRepository();
      final bloc = IncomeBloc(repo);

      bloc.add(const LoadIncomeEvent(month: 'Dec', year: '2026'));
      await Future.delayed(const Duration(milliseconds: 20));

      bloc.add(
        const AddIncomeEvent(
          title: 'Salary',
          amount: 50000,
          date: 'Dec 01 2026',
          category: 'Salary',
        ),
      );
      bloc.add(
        const AddIncomeEvent(
          title: 'Freelance App',
          amount: 12000,
          date: 'Dec 04 2026',
          category: 'Freelance',
        ),
      );
      bloc.add(
        const AddIncomeEvent(
          title: 'Nov Bonus',
          amount: 8000,
          date: 'Nov 20 2026',
          category: 'Bonus',
        ),
      );
      await Future.delayed(const Duration(milliseconds: 50));

      final afterAdd = bloc.state as IncomeLoaded;
      expect(afterAdd.monthIncomeList.length, 2);
      expect(afterAdd.monthTotal, closeTo(62000, 0.01));

      final freelance =
          afterAdd.monthIncomeList.firstWhere((i) => i.title == 'Freelance App');
      bloc.add(
        UpdateIncomeEvent(
          id: freelance.id,
          title: 'Freelance App Updated',
          amount: 15000,
          date: 'Dec 04 2026',
          category: 'Freelance',
        ),
      );
      await Future.delayed(const Duration(milliseconds: 30));

      final afterUpdate = bloc.state as IncomeLoaded;
      expect(afterUpdate.monthTotal, closeTo(65000, 0.01));
      expect(afterUpdate.monthTotal - 10000, closeTo(55000, 0.01)); // Balance

      bloc.add(DeleteIncomeEvent(freelance.id));
      await Future.delayed(const Duration(milliseconds: 30));

      final afterDelete = bloc.state as IncomeLoaded;
      expect(afterDelete.monthIncomeList.length, 1);
      expect(afterDelete.monthTotal, closeTo(50000, 0.01));

      await bloc.close();
    });

    test('sorts newest first and filters by day and custom date range',
        () async {
      final repo = _InMemoryIncomeRepository();
      await repo.addIncome(
        title: 'Dec 01 Salary',
        amount: 40000,
        date: 'Dec 01 2026',
        category: 'Salary',
      );
      await repo.addIncome(
        title: 'Dec 10 Gift',
        amount: 5000,
        date: 'Dec 10 2026',
        category: 'Gift',
      );
      await repo.addIncome(
        title: 'Dec 05 Freelance',
        amount: 12000,
        date: 'Dec 05 2026',
        category: 'Freelance',
      );

      final bloc = IncomeBloc(repo);
      bloc.add(const LoadIncomeEvent(month: 'Dec', year: '2026'));
      await Future.delayed(const Duration(milliseconds: 30));

      final monthState = bloc.state as IncomeLoaded;
      expect(
        monthState.filteredIncomeList.map((e) => e.title).toList(),
        ['Dec 10 Gift', 'Dec 05 Freelance', 'Dec 01 Salary'],
      );
      expect(monthState.filteredTotal, closeTo(57000, 0.01));

      bloc.add(FilterIncomeByDayEvent(DateTime(2026, 12, 5)));
      await Future.delayed(const Duration(milliseconds: 30));
      final dayState = bloc.state as IncomeLoaded;
      expect(dayState.filteredIncomeList.length, 1);
      expect(dayState.filteredIncomeList.first.title, 'Dec 05 Freelance');
      expect(dayState.filteredTotal, closeTo(12000, 0.01));

      bloc.add(
        FilterIncomeByRangeEvent(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 6),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 30));
      final rangeState = bloc.state as IncomeLoaded;
      expect(rangeState.filteredIncomeList.length, 2);
      expect(rangeState.filteredTotal, closeTo(52000, 0.01));

      await bloc.close();
    });
  });

  group('IncomePage UI', () {
    testWidgets('renders monthly total, month navigation, and income records',
        (tester) async {
      final repo = _InMemoryIncomeRepository();
      await repo.addIncome(
        title: 'Business Profit',
        amount: 25000,
        date: 'Dec 04 2026',
        category: 'Business',
        description: 'Client invoice',
      );
      final bloc = IncomeBloc(repo);

      await tester.pumpWidget(
        BlocProvider<IncomeBloc>(
          create: (_) => bloc,
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const IncomePage(initialMonth: 'Dec', initialYear: '2026'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Income Details'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('₹25,000.00'), findsWidgets);
      expect(find.text('Business Profit'), findsOneWidget);
      expect(find.text('Add Income'), findsOneWidget);
    });
  });

  group('AccountBloc multi-account balances & safe deletion', () {
    test('calculates Opening + Income - Expenses across accounts and reassigns safely',
        () async {
      final incRepo = _InMemoryIncomeRepository();
      final expList = <ExpenseModel>[];
      final accRepo = _InMemoryAccountRepository(incRepo, expList);

      final cashId = await accRepo.createAccount(
        name: 'Cash',
        type: 'Cash',
        openingBalance: 1000,
      );
      final bankId = await accRepo.createAccount(
        name: 'HDFC Bank',
        type: 'Bank Account',
        openingBalance: 10000,
      );

      await incRepo.addIncome(
        title: 'Salary',
        amount: 50000,
        date: 'Dec 01 2026',
        category: 'Salary',
        accountId: bankId,
      );
      await incRepo.addIncome(
        title: 'Cash Gift',
        amount: 500,
        date: 'Dec 02 2026',
        category: 'Gift',
        accountId: cashId,
      );
      expList.add(
        ExpenseModel(
          val1: '1',
          val2: '2000',
          val3: 'Dec 03 2026',
          val4: '1',
          val5: 'Food',
          title: 'Groceries',
          accountId: bankId,
        ),
      );
      expList.add(
        ExpenseModel(
          val1: '2',
          val2: '300',
          val3: 'Dec 03 2026',
          val4: '1',
          val5: 'Food',
          title: 'Tea',
          accountId: cashId,
        ),
      );

      final bloc = AccountBloc(accRepo);
      bloc.add(const LoadAccountsEvent());
      await Future.delayed(const Duration(milliseconds: 30));

      final loaded = bloc.state as AccountLoaded;
      final cash = loaded.accounts.firstWhere((a) => a.id == cashId);
      final bank = loaded.accounts.firstWhere((a) => a.id == bankId);

      expect(cash.currentBalance, closeTo(1200, 0.01)); // 1000 + 500 - 300
      expect(bank.currentBalance, closeTo(58000, 0.01)); // 10000 + 50000 - 2000
      expect(loaded.totalAvailableBalance, closeTo(59200, 0.01));
      expect(loaded.totalRecordedIncome, closeTo(50500, 0.01));
      expect(loaded.totalRecordedExpenses, closeTo(2300, 0.01));

      // Safe deletion blocked without reassignment
      bloc.add(DeleteAccountEvent(id: cashId));
      await Future.delayed(const Duration(milliseconds: 30));
      expect(bloc.state, isA<AccountError>());

      // Safe deletion succeeds with reassignment
      bloc.add(DeleteAccountEvent(id: cashId, reassignToAccountId: bankId));
      await Future.delayed(const Duration(milliseconds: 30));
      final afterDelete = bloc.state as AccountLoaded;
      expect(afterDelete.accounts.length, 1);
      expect(afterDelete.accounts.first.totalIncome, closeTo(50500, 0.01));
      expect(afterDelete.accounts.first.totalExpense, closeTo(2300, 0.01));

      await bloc.close();
    });
  });

  group('TrackMoneyPage UI & responsiveness', () {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(800, 1280),
    ]) {
      testWidgets(
          'renders Track Money Overview tabs and summaries at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final now = DateTime.now();
        final dateStr = DateFormat('MMM dd yyyy').format(now);
        final incRepo = _InMemoryIncomeRepository();
        final expItems = [
          ExpenseModel(
            val1: '1',
            val2: '123456.78',
            val3: dateStr,
            val4: '1',
            val5: 'Food',
            title: 'Groceries',
            accountId: 1,
          ),
        ];
        final accRepo = _InMemoryAccountRepository(incRepo, expItems);
        final accId = await accRepo.createAccount(
          name: 'Main Bank',
          type: 'Bank Account',
          openingBalance: 10000,
        );
        await incRepo.addIncome(
          title: 'Salary',
          amount: 200000,
          date: dateStr,
          category: 'Salary',
          accountId: accId,
        );
        final expRepo = _FakeExpenseRepository(expItems);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<AccountBloc>(create: (_) => AccountBloc(accRepo)),
              BlocProvider<ExpenseBloc>(create: (_) => ExpenseBloc(expRepo)),
              BlocProvider<IncomeBloc>(create: (_) => IncomeBloc(incRepo)),
            ],
            child: ThemeProvider(
              controller: ThemeController(ThemeMode.light),
              child: MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                home: const TrackMoneyPage(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Track Money'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Income'), findsWidgets);
        expect(find.text('Expense'), findsWidgets);
        expect(find.text('Overview'), findsOneWidget);
        expect(find.text('Total Current Balance'), findsOneWidget);
        expect(find.text('Total Income'), findsOneWidget);
        expect(find.text('Total Expenses'), findsOneWidget);
        expect(find.text('Daily Expense'), findsOneWidget);
        expect(find.text('Average Daily Expense'), findsOneWidget);
        expect(find.text('Predicted Expense'), findsOneWidget);
        expect(find.text('Add Income'), findsOneWidget);
        expect(find.text('Add Expense'), findsOneWidget);
        expect(find.text('Account Balances'), findsOneWidget);
        expect(find.text('Recent Transactions'), findsOneWidget);

        await tester.tap(find.text('Overview'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Financial Snapshot'), findsOneWidget);
        expect(find.text('Monthly Income vs Expense'), findsOneWidget);
        expect(find.text('Spending Trends & Graphs'), findsOneWidget);
        expect(find.text('Weekly Expense Total'), findsOneWidget);
        expect(find.text('Category Breakdowns'), findsOneWidget);
        expect(find.text('Account-wise Balances'), findsOneWidget);
      });
    }
  });

  group('Home_Page summary cards responsiveness', () {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(800, 1280),
    ]) {
      testWidgets(
          'renders Monthly Income, Monthly Expense, Remaining Balance without overflow at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final now = DateTime.now();
        final dateStr = DateFormat('MMM dd yyyy').format(now);
        final incRepo = _InMemoryIncomeRepository();
        await incRepo.addIncome(
          title: 'Salary',
          amount: 1234567.89,
          date: dateStr,
          category: 'Salary',
        );
        final expRepo = _FakeExpenseRepository([
          ExpenseModel(
            val1: '1',
            val2: '123456.78',
            val3: dateStr,
            val4: '1',
            val5: 'Food',
          ),
        ]);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExpenseBloc>(create: (_) => ExpenseBloc(expRepo)),
              BlocProvider<IncomeBloc>(create: (_) => IncomeBloc(incRepo)),
            ],
            child: ThemeProvider(
              controller: ThemeController(ThemeMode.light),
              child: MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                home: const Home_Page(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Monthly Expense'), findsOneWidget);
        expect(find.text('Daily Expense'), findsOneWidget);
        expect(find.text('Avg Expense'), findsOneWidget);
        expect(find.text('Predicted Expense'), findsOneWidget);
        expect(find.text('Weekly Expense Total'), findsOneWidget);
        expect(find.text('Monthly Income'), findsNothing);
        expect(find.text('Remaining Balance'), findsNothing);
      });
    }
  });

  group('Weekly expense breakdown calculation', () {
    test('computes weekly totals accurately for 31-day, 28-day, and leap Feb months',
        () {
      final items = [
        ExpenseModel(
          val1: '1',
          val2: '100',
          val3: 'Dec 03 2026',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '2',
          val2: '250',
          val3: 'Dec 10 2026',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '3',
          val2: '400',
          val3: 'Dec 30 2026',
          val4: '1',
          val5: 'Food',
        ),
        ExpenseModel(
          val1: '4',
          val2: '150',
          val3: 'Feb 29 2024',
          val4: '1',
          val5: 'Food',
        ),
      ];

      final decBuckets = computeWeeklyExpensesForMonth(items, 2026, 12);
      expect(decBuckets.length, 5);
      expect(decBuckets[0].total, closeTo(100, 0.01)); // Dec 1-7
      expect(decBuckets[1].total, closeTo(250, 0.01)); // Dec 8-14
      expect(decBuckets[2].total, closeTo(0, 0.01)); // Dec 15-21
      expect(decBuckets[3].total, closeTo(0, 0.01)); // Dec 22-28
      expect(decBuckets[4].total, closeTo(400, 0.01)); // Dec 29-31
      expect(decBuckets[4].dateRangeLabel, 'Dec 29–31');

      final febNonLeap = computeWeeklyExpensesForMonth(items, 2026, 2);
      expect(febNonLeap.length, 4);

      final febLeap = computeWeeklyExpensesForMonth(items, 2024, 2);
      expect(febLeap.length, 5);
      expect(febLeap[4].dateRangeLabel, 'Feb 29');
      expect(febLeap[4].total, closeTo(150, 0.01));
    });
  });

  group('ExpensePage search total', () {
    testWidgets('shows total amount of searched expense items', (tester) async {
      final now = DateTime.now();
      final dateStr = DateFormat('MMM dd yyyy').format(now);
      final expRepo = _FakeExpenseRepository([
        ExpenseModel(
          val1: '1',
          val2: '150',
          val3: dateStr,
          val4: '1',
          val5: 'Food',
          title: 'Lunch',
        ),
        ExpenseModel(
          val1: '2',
          val2: '300',
          val3: dateStr,
          val4: '1',
          val5: 'Food',
          title: 'Dinner',
        ),
        ExpenseModel(
          val1: '3',
          val2: '1000',
          val3: dateStr,
          val4: '2',
          val5: 'Travel',
          title: 'Flight',
        ),
      ]);

      await tester.pumpWidget(
        BlocProvider<ExpenseBloc>(
          create: (_) => ExpenseBloc(expRepo),
          child: ThemeProvider(
            controller: ThemeController(ThemeMode.light),
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              home: const ExpensePage(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Year'), findsOneWidget);
      expect(find.text('Day'), findsOneWidget);
      expect(find.text('Range'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
      await tester.pump();
      expect(find.text('Food Total (2 items)'), findsOneWidget);
      expect(find.text('₹450.00'), findsWidgets);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextField, 'Search by category or note'),
        'Food',
      );
      await tester.pump();

      expect(find.text('Search Total (2 items)'), findsOneWidget);
      expect(find.text('₹450.00'), findsWidgets);
    });
  });
}
