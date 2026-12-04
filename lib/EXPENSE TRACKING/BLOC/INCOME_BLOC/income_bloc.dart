import 'package:bloc/bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/income_repository.dart';

enum IncomeFilterMode { month, day, customRange }

sealed class IncomeEvent {
  const IncomeEvent();
}

class LoadIncomeEvent extends IncomeEvent {
  final String? month;
  final String? year;
  const LoadIncomeEvent({this.month, this.year});
}

class FilterIncomeByDayEvent extends IncomeEvent {
  final DateTime day;
  const FilterIncomeByDayEvent(this.day);
}

class FilterIncomeByRangeEvent extends IncomeEvent {
  final DateTime start;
  final DateTime end;
  const FilterIncomeByRangeEvent(this.start, this.end);
}

class AddIncomeEvent extends IncomeEvent {
  final String title;
  final double amount;
  final String date;
  final String category;
  final String description;
  final int? accountId;

  const AddIncomeEvent({
    required this.title,
    required this.amount,
    required this.date,
    this.category = 'Other',
    this.description = '',
    this.accountId,
  });
}

class UpdateIncomeEvent extends IncomeEvent {
  final int id;
  final String title;
  final double amount;
  final String date;
  final String category;
  final String description;
  final int? accountId;

  const UpdateIncomeEvent({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    this.category = 'Other',
    this.description = '',
    this.accountId,
  });
}

class DeleteIncomeEvent extends IncomeEvent {
  final int id;
  const DeleteIncomeEvent(this.id);
}

sealed class IncomeState {
  const IncomeState();
}

class IncomeInitial extends IncomeState {
  const IncomeInitial();
}

class IncomeLoading extends IncomeState {
  const IncomeLoading();
}

class IncomeLoaded extends IncomeState {
  final List<IncomeModel> allIncome;
  final List<IncomeModel> monthIncomeList;
  final double monthTotal;
  final double lifetimeTotal;
  final List<IncomeModel> filteredIncomeList;
  final double filteredTotal;
  final IncomeFilterMode filterMode;
  final DateTime? selectedDay;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final String selectedMonth;
  final String selectedYear;
  final String message;

  const IncomeLoaded({
    required this.allIncome,
    required this.monthIncomeList,
    required this.monthTotal,
    required this.lifetimeTotal,
    required this.filteredIncomeList,
    required this.filteredTotal,
    required this.filterMode,
    this.selectedDay,
    this.rangeStart,
    this.rangeEnd,
    required this.selectedMonth,
    required this.selectedYear,
    this.message = '',
  });
}

class IncomeError extends IncomeState {
  final String message;
  const IncomeError(this.message);
}

class IncomeBloc extends Bloc<IncomeEvent, IncomeState> {
  final IncomeRepository repository;
  static final DateFormat _dbDateFormat = DateFormat('MMM dd yyyy');
  String _selectedMonth = DateFormat('MMM').format(DateTime.now());
  String _selectedYear = DateFormat('yyyy').format(DateTime.now());
  IncomeFilterMode _filterMode = IncomeFilterMode.month;
  DateTime? _selectedDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;

  IncomeBloc(this.repository) : super(const IncomeInitial()) {
    on<LoadIncomeEvent>(_onLoad);
    on<FilterIncomeByDayEvent>(_onFilterByDay);
    on<FilterIncomeByRangeEvent>(_onFilterByRange);
    on<AddIncomeEvent>(_onAdd);
    on<UpdateIncomeEvent>(_onUpdate);
    on<DeleteIncomeEvent>(_onDelete);
  }

  static DateTime? parseIncomeDate(String raw) {
    try {
      return _dbDateFormat.parseStrict(raw.trim());
    } catch (_) {
      return null;
    }
  }

  static List<IncomeModel> sortNewestFirst(List<IncomeModel> items) {
    final copy = List<IncomeModel>.of(items);
    copy.sort((a, b) {
      final da = parseIncomeDate(a.date);
      final db = parseIncomeDate(b.date);
      if (da != null && db != null) {
        final cmp = db.compareTo(da);
        if (cmp != 0) return cmp;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
      return b.id.compareTo(a.id);
    });
    return copy;
  }

  Future<void> _emitLatest(
    Emitter<IncomeState> emit, {
    String message = '',
  }) async {
    final all = sortNewestFirst(await repository.fetchAllIncome());
    final lifetimeSum = all.fold<double>(0.0, (sum, i) => sum + i.amount);
    final monthList =
        filterIncomeByMonthYear(all, _selectedMonth, _selectedYear);
    final monthSum = monthList.fold<double>(0.0, (sum, i) => sum + i.amount);

    final List<IncomeModel> filtered;
    switch (_filterMode) {
      case IncomeFilterMode.month:
        filtered = monthList;
        break;
      case IncomeFilterMode.day:
        final day = _selectedDay ?? DateTime.now();
        filtered = filterIncomeByDay(all, day);
        break;
      case IncomeFilterMode.customRange:
        final start = _rangeStart ?? DateTime.now();
        final end = _rangeEnd ?? start;
        filtered = filterIncomeByRange(all, start, end);
        break;
    }
    final filteredSum =
        filtered.fold<double>(0.0, (sum, i) => sum + i.amount);

    emit(
      IncomeLoaded(
        allIncome: all,
        monthIncomeList: monthList,
        monthTotal: monthSum,
        lifetimeTotal: lifetimeSum,
        filteredIncomeList: filtered,
        filteredTotal: filteredSum,
        filterMode: _filterMode,
        selectedDay: _selectedDay,
        rangeStart: _rangeStart,
        rangeEnd: _rangeEnd,
        selectedMonth: _selectedMonth,
        selectedYear: _selectedYear,
        message: message,
      ),
    );
  }

  static List<IncomeModel> filterIncomeByMonthYear(
    List<IncomeModel> items,
    String month,
    String year,
  ) {
    return items.where((item) {
      if (item.date.length < 11) return false;
      return item.date.substring(0, 3) == month &&
          item.date.substring(7, 11) == year;
    }).toList();
  }

  static List<IncomeModel> filterIncomeByDay(
    List<IncomeModel> items,
    DateTime day,
  ) {
    final target = _dbDateFormat.format(day);
    return items.where((item) => item.date.trim() == target).toList();
  }

  static List<IncomeModel> filterIncomeByRange(
    List<IncomeModel> items,
    DateTime start,
    DateTime end,
  ) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final lower = s.isAfter(e) ? e : s;
    final upper = s.isAfter(e) ? s : e;
    return items.where((item) {
      final parsed = parseIncomeDate(item.date);
      if (parsed == null) return false;
      final d = DateTime(parsed.year, parsed.month, parsed.day);
      return !d.isBefore(lower) && !d.isAfter(upper);
    }).toList();
  }

  Future<void> _onLoad(
    LoadIncomeEvent event,
    Emitter<IncomeState> emit,
  ) async {
    _filterMode = IncomeFilterMode.month;
    if (event.month != null) _selectedMonth = event.month!;
    if (event.year != null) _selectedYear = event.year!;
    if (state is IncomeInitial) {
      emit(const IncomeLoading());
    }
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(IncomeError('Failed to load income: $e'));
    }
  }

  Future<void> _onFilterByDay(
    FilterIncomeByDayEvent event,
    Emitter<IncomeState> emit,
  ) async {
    _filterMode = IncomeFilterMode.day;
    _selectedDay = DateTime(event.day.year, event.day.month, event.day.day);
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(IncomeError('Failed to filter income: $e'));
    }
  }

  Future<void> _onFilterByRange(
    FilterIncomeByRangeEvent event,
    Emitter<IncomeState> emit,
  ) async {
    _filterMode = IncomeFilterMode.customRange;
    _rangeStart =
        DateTime(event.start.year, event.start.month, event.start.day);
    _rangeEnd = DateTime(event.end.year, event.end.month, event.end.day);
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(IncomeError('Failed to filter income: $e'));
    }
  }

  Future<void> _onAdd(
    AddIncomeEvent event,
    Emitter<IncomeState> emit,
  ) async {
    try {
      await repository.addIncome(
        title: event.title,
        amount: event.amount,
        date: event.date,
        category: event.category,
        description: event.description,
        accountId: event.accountId,
      );
      await _emitLatest(emit, message: 'Income added');
    } catch (e) {
      emit(IncomeError('Failed to add income: $e'));
    }
  }

  Future<void> _onUpdate(
    UpdateIncomeEvent event,
    Emitter<IncomeState> emit,
  ) async {
    try {
      await repository.updateIncome(
        id: event.id,
        title: event.title,
        amount: event.amount,
        date: event.date,
        category: event.category,
        description: event.description,
        accountId: event.accountId,
      );
      await _emitLatest(emit, message: 'Income updated');
    } catch (e) {
      emit(IncomeError('Failed to update income: $e'));
    }
  }

  Future<void> _onDelete(
    DeleteIncomeEvent event,
    Emitter<IncomeState> emit,
  ) async {
    try {
      await repository.deleteIncome(event.id);
      await _emitLatest(emit, message: 'Income deleted');
    } catch (e) {
      emit(IncomeError('Failed to delete income: $e'));
    }
  }
}
