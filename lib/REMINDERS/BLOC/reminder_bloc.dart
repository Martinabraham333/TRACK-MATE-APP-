import 'package:bloc/bloc.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';

sealed class ReminderEvent {
  const ReminderEvent();
}

class LoadRemindersEvent extends ReminderEvent {
  const LoadRemindersEvent();
}

class AddReminderEvent extends ReminderEvent {
  final String title;
  final String description;
  final DateTime scheduledAt;
  final String soundName;

  const AddReminderEvent({
    required this.title,
    required this.description,
    required this.scheduledAt,
    this.soundName = 'reminder_bell',
  });
}

class UpdateReminderEvent extends ReminderEvent {
  final int id;
  final String title;
  final String description;
  final DateTime scheduledAt;
  final bool isCompleted;
  final String soundName;

  const UpdateReminderEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.scheduledAt,
    required this.isCompleted,
    this.soundName = 'reminder_bell',
  });
}

class ToggleReminderCompleteEvent extends ReminderEvent {
  final int id;
  final bool isCompleted;

  const ToggleReminderCompleteEvent({
    required this.id,
    required this.isCompleted,
  });
}

class DeleteReminderEvent extends ReminderEvent {
  final int id;

  const DeleteReminderEvent(this.id);
}

class SearchRemindersEvent extends ReminderEvent {
  final String query;

  const SearchRemindersEvent(this.query);
}

sealed class ReminderState {
  const ReminderState();
}

class ReminderInitial extends ReminderState {
  const ReminderInitial();
}

class ReminderLoading extends ReminderState {
  const ReminderLoading();
}

class ReminderLoaded extends ReminderState {
  final List<ReminderModel> allReminders;
  final List<ReminderModel> filteredReminders;
  final String searchQuery;
  final String message;
  final bool isProcessing;

  const ReminderLoaded({
    required this.allReminders,
    required this.filteredReminders,
    this.searchQuery = '',
    this.message = '',
    this.isProcessing = false,
  });

  ReminderLoaded copyWith({bool? isProcessing, String? message}) {
    return ReminderLoaded(
      allReminders: allReminders,
      filteredReminders: filteredReminders,
      searchQuery: searchQuery,
      message: message ?? this.message,
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }

  List<ReminderModel> get upcomingReminders {
    final now = DateTime.now();
    return allReminders.where((r) => r.isUpcoming(now)).toList();
  }

  List<ReminderModel> get todayReminders {
    final now = DateTime.now();
    return allReminders.where((r) => !r.isCompleted && r.isToday(now)).toList();
  }

  List<ReminderModel> get overdueReminders {
    final now = DateTime.now();
    return allReminders.where((r) => r.isOverdue(now)).toList();
  }

  List<ReminderModel> get completedReminders =>
      allReminders.where((r) => r.isCompleted).toList();
}

class ReminderError extends ReminderState {
  final String message;

  const ReminderError(this.message);
}

class ReminderBloc extends Bloc<ReminderEvent, ReminderState> {
  final ReminderRepository repository;
  String _searchQuery = '';

  ReminderBloc(this.repository) : super(const ReminderInitial()) {
    on<LoadRemindersEvent>(_onLoad);
    on<AddReminderEvent>(_onAdd);
    on<UpdateReminderEvent>(_onUpdate);
    on<ToggleReminderCompleteEvent>(_onToggleComplete);
    on<DeleteReminderEvent>(_onDelete);
    on<SearchRemindersEvent>(_onSearch);
  }

  List<ReminderModel> _applyFilter(List<ReminderModel> all, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where((r) =>
            r.title.toLowerCase().contains(q) ||
            r.description.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _emitLatest(
    Emitter<ReminderState> emit, {
    String message = '',
  }) async {
    final all = await repository.fetchReminders();
    emit(ReminderLoaded(
      allReminders: all,
      filteredReminders: _applyFilter(all, _searchQuery),
      searchQuery: _searchQuery,
      message: message,
    ));
  }

  Future<void> _onLoad(
    LoadRemindersEvent event,
    Emitter<ReminderState> emit,
  ) async {
    emit(const ReminderLoading());
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(ReminderError('Failed to load reminders: $e'));
    }
  }

  void _emitProcessing(Emitter<ReminderState> emit) {
    final cur = state;
    if (cur is ReminderLoaded) {
      emit(cur.copyWith(isProcessing: true, message: ''));
    }
  }

  Future<void> _onAdd(
    AddReminderEvent event,
    Emitter<ReminderState> emit,
  ) async {
    _emitProcessing(emit);
    try {
      final id = await repository.addReminder(
        title: event.title,
        description: event.description,
        scheduledAt: event.scheduledAt,
        soundName: event.soundName,
      );
      final created = await repository.fetchReminderById(id);
      if (created != null) {
        await NotificationService.instance.schedulePersonalReminder(created);
      }
      await _emitLatest(emit, message: 'Reminder scheduled');
    } catch (e) {
      emit(ReminderError('Failed to save reminder: $e'));
    }
  }

  Future<void> _onUpdate(
    UpdateReminderEvent event,
    Emitter<ReminderState> emit,
  ) async {
    _emitProcessing(emit);
    try {
      await repository.updateReminder(
        id: event.id,
        title: event.title,
        description: event.description,
        scheduledAt: event.scheduledAt,
        isCompleted: event.isCompleted,
        soundName: event.soundName,
      );
      final updated = await repository.fetchReminderById(event.id);
      if (updated != null) {
        await NotificationService.instance.schedulePersonalReminder(updated);
      }
      await _emitLatest(emit, message: 'Reminder updated');
    } catch (e) {
      emit(ReminderError('Failed to update reminder: $e'));
    }
  }

  Future<void> _onToggleComplete(
    ToggleReminderCompleteEvent event,
    Emitter<ReminderState> emit,
  ) async {
    _emitProcessing(emit);
    try {
      await repository.setCompleted(
        id: event.id,
        isCompleted: event.isCompleted,
      );
      if (event.isCompleted) {
        await NotificationService.instance.cancelPersonalReminder(event.id);
      } else {
        final item = await repository.fetchReminderById(event.id);
        if (item != null) {
          await NotificationService.instance.schedulePersonalReminder(item);
        }
      }
      await _emitLatest(
        emit,
        message: event.isCompleted
            ? 'Reminder marked completed'
            : 'Reminder reopened',
      );
    } catch (e) {
      emit(ReminderError('Failed to update reminder status: $e'));
    }
  }

  Future<void> _onDelete(
    DeleteReminderEvent event,
    Emitter<ReminderState> emit,
  ) async {
    _emitProcessing(emit);
    try {
      await repository.deleteReminder(event.id);
      await NotificationService.instance.cancelPersonalReminder(event.id);
      await _emitLatest(emit, message: 'Reminder deleted');
    } catch (e) {
      emit(ReminderError('Failed to delete reminder: $e'));
    }
  }

  Future<void> _onSearch(
    SearchRemindersEvent event,
    Emitter<ReminderState> emit,
  ) async {
    _searchQuery = event.query;
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(ReminderError('Failed to search reminders: $e'));
    }
  }
}
