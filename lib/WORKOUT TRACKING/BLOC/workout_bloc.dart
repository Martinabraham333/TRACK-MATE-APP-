import 'package:bloc/bloc.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

sealed class WorkoutEvent {
  const WorkoutEvent();
}

class LoadWorkoutsEvent extends WorkoutEvent {
  const LoadWorkoutsEvent();
}

class SelectWorkoutDateEvent extends WorkoutEvent {
  final DateTime date;
  const SelectWorkoutDateEvent(this.date);
}

class AddWorkoutEvent extends WorkoutEvent {
  final String name;
  final String description;
  final String type;
  final int? targetDuration;
  const AddWorkoutEvent({
    required this.name,
    required this.description,
    required this.type,
    this.targetDuration,
  });
}

class UpdateWorkoutEvent extends WorkoutEvent {
  final int id;
  final String name;
  final String description;
  final String type;
  final int? targetDuration;
  const UpdateWorkoutEvent({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    this.targetDuration,
  });
}

class DeleteWorkoutEvent extends WorkoutEvent {
  final int id;
  const DeleteWorkoutEvent(this.id);
}

class LogWorkoutSessionEvent extends WorkoutEvent {
  final int workoutId;
  final String date;
  final int durationMinutes;
  final int sessionsCount;
  final String notes;
  const LogWorkoutSessionEvent({
    required this.workoutId,
    required this.date,
    required this.durationMinutes,
    required this.sessionsCount,
    this.notes = '',
  });
}

class UpdateWorkoutLogEvent extends WorkoutEvent {
  final int logId;
  final int durationMinutes;
  final int sessionsCount;
  final String notes;
  const UpdateWorkoutLogEvent({
    required this.logId,
    required this.durationMinutes,
    required this.sessionsCount,
    this.notes = '',
  });
}

class DeleteWorkoutLogEvent extends WorkoutEvent {
  final int logId;
  const DeleteWorkoutLogEvent(this.logId);
}

sealed class WorkoutState {
  const WorkoutState();
}

class WorkoutInitial extends WorkoutState {
  const WorkoutInitial();
}

class WorkoutLoading extends WorkoutState {
  const WorkoutLoading();
}

class WorkoutLoaded extends WorkoutState {
  final List<WorkoutModel> workouts;
  final List<WorkoutLogModel> allLogs;
  final DateTime selectedDate;
  final List<WorkoutLogModel> selectedDateLogs;
  final WorkoutAnalytics analytics;
  final String message;

  const WorkoutLoaded({
    required this.workouts,
    required this.allLogs,
    required this.selectedDate,
    required this.selectedDateLogs,
    required this.analytics,
    this.message = '',
  });
}

class WorkoutError extends WorkoutState {
  final String message;
  const WorkoutError(this.message);
}

class WorkoutBloc extends Bloc<WorkoutEvent, WorkoutState> {
  final WorkoutRepository repository;
  DateTime _selectedDate = WorkoutAnalytics.dateOnly(DateTime.now());

  WorkoutBloc(this.repository) : super(const WorkoutInitial()) {
    on<LoadWorkoutsEvent>(_onLoad);
    on<SelectWorkoutDateEvent>(_onSelectDate);
    on<AddWorkoutEvent>(_onAddWorkout);
    on<UpdateWorkoutEvent>(_onUpdateWorkout);
    on<DeleteWorkoutEvent>(_onDeleteWorkout);
    on<LogWorkoutSessionEvent>(_onLogSession);
    on<UpdateWorkoutLogEvent>(_onUpdateLog);
    on<DeleteWorkoutLogEvent>(_onDeleteLog);
  }

  Future<void> _emitLatest(Emitter<WorkoutState> emit,
      {String message = ''}) async {
    final workouts = await repository.fetchWorkouts();
    final logs = await repository.fetchAllLogs();
    final selectedKey = WorkoutAnalytics.formatKey(_selectedDate);
    final selectedLogs = logs.where((l) => l.date == selectedKey).toList();
    final analytics = WorkoutAnalytics.compute(workouts: workouts, logs: logs);
    emit(WorkoutLoaded(
      workouts: workouts,
      allLogs: logs,
      selectedDate: _selectedDate,
      selectedDateLogs: selectedLogs,
      analytics: analytics,
      message: message,
    ));
  }

  Future<void> _onLoad(
      LoadWorkoutsEvent event, Emitter<WorkoutState> emit) async {
    emit(const WorkoutLoading());
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(WorkoutError('Failed to load workouts: $e'));
    }
  }

  Future<void> _onSelectDate(
      SelectWorkoutDateEvent event, Emitter<WorkoutState> emit) async {
    _selectedDate = WorkoutAnalytics.dateOnly(event.date);
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(WorkoutError('Failed to filter workout date: $e'));
    }
  }

  Future<void> _onAddWorkout(
      AddWorkoutEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.addWorkout(
        name: event.name,
        description: event.description,
        type: event.type,
        targetDuration: event.targetDuration,
      );
      await _emitLatest(emit, message: 'Workout added');
    } catch (e) {
      emit(WorkoutError('Failed to add workout: $e'));
    }
  }

  Future<void> _onUpdateWorkout(
      UpdateWorkoutEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.updateWorkout(
        id: event.id,
        name: event.name,
        description: event.description,
        type: event.type,
        targetDuration: event.targetDuration,
      );
      await _emitLatest(emit, message: 'Workout updated');
    } catch (e) {
      emit(WorkoutError('Failed to update workout: $e'));
    }
  }

  Future<void> _onDeleteWorkout(
      DeleteWorkoutEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.deleteWorkout(event.id);
      await _emitLatest(emit, message: 'Workout deleted');
    } catch (e) {
      emit(WorkoutError('Failed to delete workout: $e'));
    }
  }

  Future<void> _onLogSession(
      LogWorkoutSessionEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.logWorkoutSession(
        workoutId: event.workoutId,
        date: event.date,
        durationMinutes: event.durationMinutes,
        sessionsCount: event.sessionsCount,
        notes: event.notes,
      );
      await _emitLatest(emit, message: 'Workout session recorded');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to record workout session: $e'));
    }
  }

  Future<void> _onUpdateLog(
      UpdateWorkoutLogEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.updateWorkoutLog(
        logId: event.logId,
        durationMinutes: event.durationMinutes,
        sessionsCount: event.sessionsCount,
        notes: event.notes,
      );
      await _emitLatest(emit, message: 'Workout session updated');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to update workout session: $e'));
    }
  }

  Future<void> _onDeleteLog(
      DeleteWorkoutLogEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.deleteWorkoutLog(event.logId);
      await _emitLatest(emit, message: 'Workout session removed');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to remove workout session: $e'));
    }
  }

  Future<void> _syncWorkoutReminders() async {
    final workouts = await repository.fetchWorkouts();
    final logs = await repository.fetchAllLogs();
    final completed = NotificationPlanner.isWorkoutCompletedForDate(
      workouts,
      logs,
      DateTime.now(),
    );
    await NotificationService.instance.syncSingleModule(
      module: NotificationModule.workout,
      isCompletedToday: completed,
    );
  }
}
