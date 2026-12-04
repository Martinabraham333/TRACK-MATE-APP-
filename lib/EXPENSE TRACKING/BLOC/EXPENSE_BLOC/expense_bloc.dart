import 'package:bloc/bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';

part 'expense_event.dart';
part 'expense_state.dart';
part 'expense_bloc.freezed.dart';

class ExpenseBloc extends Bloc<ExpenseEvent, ExpenseState> {
  final ExpenseRepository repository;
  ExpenseBloc(this.repository) : super(ExpenseState.initial()) {
    on<AddExpense>(_addExpense);
    on<FetchExpense>(_fetchExpense);
    on<UpdateExpense>(_updateExpense);
    on<DeleteExpense>(_deleteExpense);
    on<FilterExpense>(_filterExpense);
    on<FilterExpenseByDate>(_filterExpenseByDate);
    on<FilterExpenseByRange>(_filterExpenseByRange);
  }

  _addExpense(AddExpense event, Emitter<ExpenseState> state) async {
    emit(const ExpenseState.loading());
    try {
      await repository.addExpense(
        event.expense,
        event.date,
        event.category_id,
        event.note,
        event.title,
        event.accountId,
      );
      await _syncExpenseReminders();
      await _emitRefreshedMonthState(state);
    } catch (e) {
      emit(const ExpenseState.error('Error while inserting expense'));
      print('Error while inserting expense');
    }
  }

  Future<void> _syncExpenseReminders() async {
    final todayKey = DateFormat('MMM dd yyyy').format(DateTime.now());
    final dayExpenses = await repository.fetchExpenseByDate(todayKey);
    final completed = dayExpenses is List && dayExpenses.isNotEmpty;
    await NotificationService.instance.syncSingleModule(
      module: NotificationModule.expense,
      isCompletedToday: completed,
    );
  }

  _fetchExpense(FetchExpense event, Emitter<ExpenseState> state) async {
    print("CALLING FETCH EXPENSE");
    emit(const ExpenseState.loading());
    try {
      final Expensedata = await repository.fetchExpense();
      if (Expensedata.isEmpty) {
        emit(ExpenseState.loaded('', [], '', 0.0, [], 0.0, 0.0, [], false));
      } else {
        final double monthExpense = (await repository.monthlyExpense(
                event.FilterMonth, event.FilterYear) as num)
            .toDouble();
        final double dayExpense =
            (await repository.dayExpense(event.day) as num).toDouble();
        List categoryExpense = await calculatingTotalExpensInMonth(
            Expensedata, monthExpense, event.FilterMonth, event.FilterYear);

        print("categoryExpense  $categoryExpense");
        double averageExpense = await calculatingAverageExpense(
          Expensedata,
          monthExpense,
          event.FilterMonth,
          event.FilterYear,
        );
        double predictedExpense = await calculatingPredictedExpense(
          Expensedata,
          monthExpense,
          event.FilterMonth,
          event.FilterYear,
        );

        List eachDayTotalExpenseList =
            await calculatingEachDayExpense(Expensedata);
        List ExpensedataModified =
            await modifyingExpenseList(Expensedata, eachDayTotalExpenseList);
        emit(ExpenseState.loaded(
            '',
            ExpensedataModified,
            monthExpense,
            dayExpense,
            categoryExpense,
            averageExpense,
            predictedExpense,
            eachDayTotalExpenseList,
            event.pdfLoading));
      }
    } catch (e) {
      emit(const ExpenseState.error('Error while fetching expense '));
      print('Error while fetching expense /// $e');
    }
  }

  _filterExpenseByDate(
      FilterExpenseByDate event, Emitter<ExpenseState> state) async {
    print("CALLING FILTER FETCH EXPENSE");
    emit(const ExpenseState.loading());
    try {
      final Expensedata = await repository.fetchExpenseByDate(event.date);

      List eachDayTotalExpenseList =
          await calculatingEachDayExpense(Expensedata);
      List ExpensedataModified =
          await modifyingExpenseList(Expensedata, eachDayTotalExpenseList);
      emit(ExpenseState.loaded('', ExpensedataModified, 0.0, 0.0, [], 0.0, 0.0,
          eachDayTotalExpenseList, false));
    } catch (e) {
      emit(const ExpenseState.error('Error while fetching expense '));
      print('Error while fetching expense /// $e');
    }
  }

  _updateExpense(UpdateExpense event, Emitter<ExpenseState> state) async {
    emit(const ExpenseState.loading());
    try {
      await repository.updateExpense(
        event.expense_Id,
        event.expense,
        event.date,
        event.category_id,
        event.note,
        event.title,
        event.accountId,
      );
      await _syncExpenseReminders();
      await _emitRefreshedMonthState(state);
    } catch (e) {
      emit(const ExpenseState.error('Error while updating expense'));
      print('Error while inserting expense');
    }
  }

  _deleteExpense(DeleteExpense event, Emitter<ExpenseState> state) async {
    emit(const ExpenseState.loading());
    try {
      await repository.deleteExpense(event.expense_Id);
      await _syncExpenseReminders();
      await _emitRefreshedMonthState(state);
    } catch (e) {
      emit(const ExpenseState.error('Error while deleting expense'));
      print('Error while deleting expense $e');
    }
  }

  Future<void> _emitRefreshedMonthState(Emitter<ExpenseState> emit) async {
    final now = DateTime.now();
    final month = DateFormat('MMM').format(now);
    final year = DateFormat('yyyy').format(now);
    final today = DateFormat('MMM dd yyyy').format(now);

    final expensedata = await repository.fetchExpense();
    if (expensedata.isEmpty) {
      emit(ExpenseState.loaded('', [], '', 0.0, [], 0.0, 0.0, [], false));
      return;
    }

    final double monthExpense =
        (await repository.monthlyExpense(month, year) as num).toDouble();
    final double dayExpense =
        (await repository.dayExpense(today) as num).toDouble();
    final List categoryExpense = await calculatingTotalExpensInMonth(
        expensedata, monthExpense, month, year);
    final double averageExpense = await calculatingAverageExpense(
      expensedata,
      monthExpense,
      month,
      year,
    );
    final double predictedExpense = await calculatingPredictedExpense(
      expensedata,
      monthExpense,
      month,
      year,
    );
    final List eachDayTotalExpenseList =
        await calculatingEachDayExpense(expensedata);
    List expensedataModified =
        await modifyingExpenseList(expensedata, eachDayTotalExpenseList);
    expensedataModified = expensedataModified.where((item) {
      final d = item['DATE'].toString();
      return d.length >= 11 &&
          d.substring(0, 3) == month &&
          d.substring(7, 11) == year;
    }).toList();

    emit(ExpenseState.loaded(
      '',
      expensedataModified,
      monthExpense,
      dayExpense,
      categoryExpense,
      averageExpense,
      predictedExpense,
      eachDayTotalExpenseList,
      false,
    ));
  }

  _filterExpenseByRange(
      FilterExpenseByRange event, Emitter<ExpenseState> state) async {
    emit(const ExpenseState.loading());
    try {
      final all = await repository.fetchExpense();
      final s = DateTime(event.start.year, event.start.month, event.start.day);
      final e = DateTime(event.end.year, event.end.month, event.end.day);
      final lower = s.isAfter(e) ? e : s;
      final upper = s.isAfter(e) ? s : e;
      final formatter = DateFormat('MMM dd yyyy');
      final filtered = <ExpenseModel>[];
      double rangeTotal = 0.0;

      for (final item in all) {
        try {
          final parsed = formatter.parseStrict(item.val3.toString().trim());
          final d = DateTime(parsed.year, parsed.month, parsed.day);
          if (!d.isBefore(lower) && !d.isAfter(upper)) {
            filtered.add(item);
            rangeTotal += double.tryParse(item.val2.toString()) ?? 0.0;
          }
        } catch (_) {}
      }

      final eachDayTotalExpenseList = await calculatingEachDayExpense(filtered);
      final expensedataModified =
          await modifyingExpenseList(filtered, eachDayTotalExpenseList);

      emit(ExpenseState.loaded(
        '',
        expensedataModified,
        rangeTotal,
        0.0,
        [],
        0.0,
        0.0,
        eachDayTotalExpenseList,
        false,
      ));
    } catch (e) {
      emit(const ExpenseState.error('Error while filtering expense range'));
    }
  }

  _filterExpense(FilterExpense event, Emitter<ExpenseState> state) async {
    print("BLOC FILTER EXPENSE CALLED");
    final Expensedata = await repository.fetchExpense();

    final double monthExpense =
        (await repository.monthlyExpense(event.Month, event.Year) as num)
            .toDouble();
    final double dayExpense = (await repository
            .dayExpense(DateFormat('MMM dd yyyy').format(DateTime.now())) as num)
        .toDouble();
    List categoryExpense = await calculatingTotalExpensInMonth(
        Expensedata, monthExpense, event.Month, event.Year);

    double averageExpense = await calculatingAverageExpense(
      Expensedata,
      monthExpense,
      event.Month,
      event.Year,
    );
    double predictedExpense = await calculatingPredictedExpense(
      Expensedata,
      monthExpense,
      event.Month,
      event.Year,
    );

    List eachDayTotalExpenseList = await calculatingEachDayExpense(
      Expensedata,
    );
    List ExpensedataModified =
        await modifyingExpenseList(Expensedata, eachDayTotalExpenseList);

    ExpensedataModified = ExpensedataModified.where((item) {
      return item['DATE'].toString().substring(0, 3) ==
              event.Month.toString() &&
          item['DATE'].toString().substring(7, 11) == event.Year.toString();
    }).toList();
    print("BLOC FILTER EXPENSE ExpensedataModified  $ExpensedataModified");
    emit(ExpenseState.loaded(
        '',
        ExpensedataModified,
        monthExpense,
        dayExpense,
        categoryExpense,
        averageExpense,
        predictedExpense,
        eachDayTotalExpenseList,
        event.pdfLoading));
  }
}

List _filterExpensesByMonthYear(List expenseData, dynamic month, dynamic year) {
  final monthStr = month.toString();
  final yearStr = year.toString();
  return expenseData.where((item) {
    final dateStr = item.val3.toString();
    if (dateStr.length < 11) return false;
    return dateStr.substring(0, 3) == monthStr &&
        dateStr.substring(7, 11) == yearStr;
  }).toList();
}

calculatingTotalExpensInMonth(Expensedata, monthExpense, Month, Year) {
  final double totalMonthExpense = (monthExpense as num).toDouble();
  final List filteredList = _filterExpensesByMonthYear(Expensedata, Month, Year);

  final Map<String, String> categoriesById = {};
  for (var element in filteredList) {
    categoriesById[element.val4.toString()] = element.val5.toString();
  }

  final List categoryExpense = [];
  for (final entry in categoriesById.entries) {
    double totalCategExpense = 0.0;
    for (var expense in filteredList) {
      if (entry.key == expense.val4.toString()) {
        totalCategExpense += double.tryParse(expense.val2.toString()) ?? 0.0;
      }
    }
    final double percentage = totalMonthExpense > 0
        ? (totalCategExpense / totalMonthExpense) * 100
        : 0.0;
    categoryExpense.add({
      'CATEG_ID': entry.key,
      'CATEG_NAME': entry.value,
      'AMOUNT': totalCategExpense,
      'PERCENTAGE': percentage,
    });
  }
  categoryExpense.sort((a, b) =>
      (b['AMOUNT'] as num).toDouble().compareTo((a['AMOUNT'] as num).toDouble()));
  return categoryExpense;
}

calculatingAverageExpense(Expensedata, monthExpense, Month, Year) {
  final List filteredList = _filterExpensesByMonthYear(Expensedata, Month, Year);
  if (filteredList.isEmpty) return 0.0;

  final int numberOfDays =
      filteredList.map((item) => item.val3.toString()).toSet().length;
  if (numberOfDays == 0) return 0.0;

  final double totalMonthExpense = (monthExpense as num).toDouble();
  return totalMonthExpense / numberOfDays;
}

calculatingPredictedExpense(Expensedata, monthExpense, Month, Year) {
  final double totalMonthExpense = (monthExpense as num).toDouble();
  if (totalMonthExpense <= 0) return 0.0;

  final DateTime today = DateTime.now();
  DateTime selectedMonthDate;
  try {
    selectedMonthDate = DateFormat('MMM yyyy').parse('${Month.toString()} ${Year.toString()}');
  } catch (_) {
    return totalMonthExpense;
  }

  final int daysInMonth =
      DateTime(selectedMonthDate.year, selectedMonthDate.month + 1, 0).day;

  if (selectedMonthDate.year != today.year ||
      selectedMonthDate.month != today.month) {
    return totalMonthExpense;
  }

  final List filteredList = _filterExpensesByMonthYear(Expensedata, Month, Year);
  int maxRecordedDay = today.day;
  final DateFormat formatter = DateFormat('MMM dd yyyy');
  for (var item in filteredList) {
    try {
      final DateTime parsed = formatter.parse(item.val3.toString());
      if (parsed.day > maxRecordedDay) {
        maxRecordedDay = parsed.day;
      }
    } catch (_) {}
  }

  final int elapsedDays = maxRecordedDay < 1 ? 1 : maxRecordedDay;
  return (totalMonthExpense / elapsedDays) * daysInMonth;
}

calculatingEachDayExpense(
  Expensedata,
) {
  List eachDayTotalExpenseList = [];
  List eachDayList = [];
  List eachDayListUniq = [];
  for (var element in Expensedata) {
    eachDayList.add(element.val3);
  }
  eachDayListUniq = eachDayList.toSet().toList();

  for (var date in eachDayListUniq) {
    double totalDayExpense = 0.0;
    for (var item in Expensedata) {
      if (date == item.val3) {
        totalDayExpense =
            totalDayExpense + (double.tryParse(item.val2.toString()) ?? 0.0);
      }
    }
    eachDayTotalExpenseList.add({"DATE": date, "EXPENSE": totalDayExpense});
  }

  return eachDayTotalExpenseList;
}

modifyingExpenseList(Expensedata, eachDayTotalExpenseList) {
  List ExpensedataModified = [];
  for (var item in eachDayTotalExpenseList) {
    for (var element in Expensedata) {
      if (item['DATE'] == element.val3) {
        ExpensedataModified.add({
          "EXPENSE_ID": element.val1,
          "AMOUNT": element.val2,
          "DATE": element.val3,
          "CATEG_ID": element.val4,
          "CATEG_NAME": element.val5,
          "NOTE": element.note,
          "TITLE": element.title,
          "ACCOUNT_ID": element.accountId,
          "ACCOUNT_NAME": element.accountName,
          "DAY_EXPENSE": item['EXPENSE'],
        });
      }
    }
  }
  final DateFormat formatter = DateFormat('MMM dd yyyy');
  ExpensedataModified.sort((a, b) {
    try {
      final dateA = formatter.parse(a['DATE'].toString());
      final dateB = formatter.parse(b['DATE'].toString());
      return dateB.compareTo(dateA);
    } catch (_) {
      return b['DATE'].toString().compareTo(a['DATE'].toString());
    }
  });

  return ExpensedataModified;
}
