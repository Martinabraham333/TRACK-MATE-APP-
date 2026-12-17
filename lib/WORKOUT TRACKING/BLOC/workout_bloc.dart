import 'package:bloc/bloc.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_rewards_models.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';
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

class AddExerciseEvent extends WorkoutEvent {
  final String name;
  final String category;
  const AddExerciseEvent({required this.name, required this.category});
}

class UpdateExerciseEvent extends WorkoutEvent {
  final int id;
  final String name;
  final String category;
  const UpdateExerciseEvent({
    required this.id,
    required this.name,
    required this.category,
  });
}

class DeleteExerciseEvent extends WorkoutEvent {
  final int id;
  const DeleteExerciseEvent(this.id);
}

class AddExerciseToWorkoutEvent extends WorkoutEvent {
  final String workoutDate;
  final int? exerciseId;
  final String? exerciseName;
  final String exerciseCategory;
  final bool isCustomExercise;
  final ExerciseMeasurementType measurementType;
  final double targetValue;
  final int sets;
  final int reps;
  final double weight;
  const AddExerciseToWorkoutEvent({
    required this.workoutDate,
    this.exerciseId,
    this.exerciseName,
    this.exerciseCategory = 'Other',
    this.isCustomExercise = false,
    this.measurementType = ExerciseMeasurementType.reps,
    required this.targetValue,
    this.sets = 3,
    this.reps = 10,
    this.weight = 0.0,
  });
}

class UpdateWorkoutDetailEvent extends WorkoutEvent {
  final int detailId;
  final int workoutId;
  final int sets;
  final int reps;
  final double weight;
  final ExerciseMeasurementType measurementType;
  final double targetValue;
  final double completedValue;
  final bool isCompleted;
  final bool isSkipped;
  const UpdateWorkoutDetailEvent({
    required this.detailId,
    required this.workoutId,
    required this.sets,
    required this.reps,
    required this.weight,
    required this.measurementType,
    required this.targetValue,
    required this.completedValue,
    required this.isCompleted,
    required this.isSkipped,
  });
}

class DeleteWorkoutDetailEvent extends WorkoutEvent {
  final int detailId;
  final int workoutId;
  const DeleteWorkoutDetailEvent({
    required this.detailId,
    required this.workoutId,
  });
}

class UpdateDailyWorkoutNotesEvent extends WorkoutEvent {
  final String workoutDate;
  final String notes;
  const UpdateDailyWorkoutNotesEvent({
    required this.workoutDate,
    required this.notes,
  });
}

class CompleteDailyWorkoutEvent extends WorkoutEvent {
  final int workoutId;
  const CompleteDailyWorkoutEvent(this.workoutId);
}

class CopyWorkoutFromDateEvent extends WorkoutEvent {
  final String sourceDate;
  final String targetDate;
  const CopyWorkoutFromDateEvent({
    required this.sourceDate,
    required this.targetDate,
  });
}

class DeleteDailyWorkoutEvent extends WorkoutEvent {
  final int workoutId;
  const DeleteDailyWorkoutEvent(this.workoutId);
}

class AddWorkoutRewardEvent extends WorkoutEvent {
  final String title;
  final String emoji;
  final int targetPoints;

  const AddWorkoutRewardEvent({
    required this.title,
    required this.emoji,
    required this.targetPoints,
  });
}

class UpdateWorkoutRewardEvent extends WorkoutEvent {
  final int id;
  final String title;
  final String emoji;
  final int targetPoints;

  const UpdateWorkoutRewardEvent({
    required this.id,
    required this.title,
    required this.emoji,
    required this.targetPoints,
  });
}

class DeleteWorkoutRewardEvent extends WorkoutEvent {
  final int id;
  const DeleteWorkoutRewardEvent(this.id);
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
  final List<ExerciseItem> exercises;
  final List<DailyWorkout> dailyWorkouts;
  final DailyWorkout? todayWorkout;
  final WorkoutProgressStats progressStats;
  final List<WorkoutRewardItem> rewards;
  final WeeklyPointsSummary currentWeekSummary;
  final List<WeeklyPointsSummary> previousWeeks;
  final String message;
  final bool isProcessing;

  const WorkoutLoaded({
    required this.workouts,
    required this.allLogs,
    required this.selectedDate,
    required this.selectedDateLogs,
    required this.analytics,
    this.exercises = const [],
    this.dailyWorkouts = const [],
    this.todayWorkout,
    required this.progressStats,
    this.rewards = const [],
    required this.currentWeekSummary,
    this.previousWeeks = const [],
    this.message = '',
    this.isProcessing = false,
  });

  WorkoutLoaded copyWith({bool? isProcessing, String? message}) {
    return WorkoutLoaded(
      workouts: workouts,
      allLogs: allLogs,
      selectedDate: selectedDate,
      selectedDateLogs: selectedDateLogs,
      analytics: analytics,
      exercises: exercises,
      dailyWorkouts: dailyWorkouts,
      todayWorkout: todayWorkout,
      progressStats: progressStats,
      rewards: rewards,
      currentWeekSummary: currentWeekSummary,
      previousWeeks: previousWeeks,
      message: message ?? this.message,
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }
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
    on<AddExerciseEvent>(_onAddExercise);
    on<UpdateExerciseEvent>(_onUpdateExercise);
    on<DeleteExerciseEvent>(_onDeleteExercise);
    on<AddExerciseToWorkoutEvent>(_onAddExerciseToWorkout);
    on<UpdateWorkoutDetailEvent>(_onUpdateWorkoutDetail);
    on<DeleteWorkoutDetailEvent>(_onDeleteWorkoutDetail);
    on<UpdateDailyWorkoutNotesEvent>(_onUpdateDailyNotes);
    on<CompleteDailyWorkoutEvent>(_onCompleteDailyWorkout);
    on<CopyWorkoutFromDateEvent>(_onCopyWorkoutFromDate);
    on<DeleteDailyWorkoutEvent>(_onDeleteDailyWorkout);
    on<AddWorkoutRewardEvent>(_onAddReward);
    on<UpdateWorkoutRewardEvent>(_onUpdateReward);
    on<DeleteWorkoutRewardEvent>(_onDeleteReward);
  }

  Future<void> _emitLatest(Emitter<WorkoutState> emit,
      {String message = ''}) async {
    final workouts = await repository.fetchWorkouts();
    final logs = await repository.fetchAllLogs();
    final selectedKey = WorkoutAnalytics.formatKey(_selectedDate);
    final selectedLogs = logs.where((l) => l.date == selectedKey).toList();
    final analytics = WorkoutAnalytics.compute(workouts: workouts, logs: logs);

    final exercises = await repository.fetchExercises();
    final dailyWorkouts = await repository.fetchAllDailyWorkouts();
    final todayKey = WorkoutAnalytics.formatKey(DateTime.now());
    DailyWorkout? todayWorkout;
    for (final w in dailyWorkouts) {
      if (w.workoutDate == todayKey) {
        todayWorkout = w;
        break;
      }
    }
    final progressStats = WorkoutProgressStats.fromWorkouts(dailyWorkouts);
    final rewards = await repository.fetchRewards();
    final weekly = WeeklyPointsSummary.buildWeeklySummaries(
      dailyWorkouts: dailyWorkouts,
      logs: logs,
    );

    emit(WorkoutLoaded(
      workouts: workouts,
      allLogs: logs,
      selectedDate: _selectedDate,
      selectedDateLogs: selectedLogs,
      analytics: analytics,
      exercises: exercises,
      dailyWorkouts: dailyWorkouts,
      todayWorkout: todayWorkout,
      progressStats: progressStats,
      rewards: rewards,
      currentWeekSummary: weekly.currentWeek,
      previousWeeks: weekly.previousWeeks,
      message: message,
    ));
  }

  void _emitProcessing(Emitter<WorkoutState> emit) {
    final cur = state;
    if (cur is WorkoutLoaded) {
      emit(cur.copyWith(isProcessing: true, message: ''));
    }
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

  Future<void> _onAddExercise(
      AddExerciseEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.addExercise(name: event.name, category: event.category);
      await _emitLatest(emit, message: 'Exercise added');
    } catch (e) {
      await _emitLatest(emit, message: '$e');
    }
  }

  Future<void> _onUpdateExercise(
      UpdateExerciseEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.updateExercise(
        id: event.id,
        name: event.name,
        category: event.category,
      );
      await _emitLatest(emit, message: 'Exercise updated');
    } catch (e) {
      await _emitLatest(emit, message: '$e');
    }
  }

  Future<void> _onDeleteExercise(
      DeleteExerciseEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.deleteExercise(event.id);
      await _emitLatest(emit, message: 'Exercise deleted');
    } catch (e) {
      await _emitLatest(emit, message: e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> _onAddExerciseToWorkout(
      AddExerciseToWorkoutEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.addExerciseToDate(
        workoutDate: event.workoutDate,
        exerciseId: event.exerciseId,
        exerciseName: event.exerciseName,
        exerciseCategory: event.exerciseCategory,
        isCustomExercise: event.isCustomExercise,
        measurementType: event.measurementType,
        targetValue: event.targetValue,
        sets: event.sets,
        reps: event.reps,
        weight: event.weight,
      );
      await _emitLatest(emit, message: 'Exercise added to workout');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to add exercise to workout: $e'));
    }
  }

  Future<void> _onUpdateWorkoutDetail(
      UpdateWorkoutDetailEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.updateWorkoutDetail(
        detailId: event.detailId,
        workoutId: event.workoutId,
        sets: event.sets,
        reps: event.reps,
        weight: event.weight,
        measurementType: event.measurementType,
        targetValue: event.targetValue,
        completedValue: event.completedValue,
        isCompleted: event.isCompleted,
        isSkipped: event.isSkipped,
      );
      await _emitLatest(emit);
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to update exercise: $e'));
    }
  }

  Future<void> _onDeleteWorkoutDetail(
      DeleteWorkoutDetailEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.deleteWorkoutDetail(
        detailId: event.detailId,
        workoutId: event.workoutId,
      );
      await _emitLatest(emit, message: 'Exercise removed from workout');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to remove exercise: $e'));
    }
  }

  Future<void> _onUpdateDailyNotes(
      UpdateDailyWorkoutNotesEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.updateDailyWorkoutNotes(
        workoutDate: event.workoutDate,
        notes: event.notes,
      );
      await _emitLatest(emit, message: 'Workout notes saved');
    } catch (e) {
      emit(WorkoutError('Failed to save notes: $e'));
    }
  }

  Future<void> _onCompleteDailyWorkout(
      CompleteDailyWorkoutEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.markDailyWorkoutCompleted(event.workoutId);
      await _emitLatest(emit, message: 'Workout marked as completed!');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to complete workout: $e'));
    }
  }

  Future<void> _onCopyWorkoutFromDate(
      CopyWorkoutFromDateEvent event, Emitter<WorkoutState> emit) async {
    try {
      final count = await repository.copyWorkoutFromDate(
        sourceDate: event.sourceDate,
        targetDate: event.targetDate,
      );
      await _emitLatest(emit, message: 'Copied $count exercise(s) to workout');
      await _syncWorkoutReminders();
    } catch (e) {
      await _emitLatest(emit, message: e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> _onDeleteDailyWorkout(
      DeleteDailyWorkoutEvent event, Emitter<WorkoutState> emit) async {
    try {
      await repository.deleteDailyWorkout(event.workoutId);
      await _emitLatest(emit, message: 'Workout record deleted');
      await _syncWorkoutReminders();
    } catch (e) {
      emit(WorkoutError('Failed to delete workout: $e'));
    }
  }

  Future<void> _onAddReward(
      AddWorkoutRewardEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.addReward(
        title: event.title,
        emoji: event.emoji,
        targetPoints: event.targetPoints,
      );
      await _emitLatest(emit, message: 'Reward added');
    } catch (e) {
      emit(WorkoutError('Failed to add reward: $e'));
    }
  }

  Future<void> _onUpdateReward(
      UpdateWorkoutRewardEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.updateReward(
        id: event.id,
        title: event.title,
        emoji: event.emoji,
        targetPoints: event.targetPoints,
      );
      await _emitLatest(emit, message: 'Reward updated');
    } catch (e) {
      emit(WorkoutError('Failed to update reward: $e'));
    }
  }

  Future<void> _onDeleteReward(
      DeleteWorkoutRewardEvent event, Emitter<WorkoutState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.deleteReward(event.id);
      await _emitLatest(emit, message: 'Reward deleted');
    } catch (e) {
      emit(WorkoutError('Failed to delete reward: $e'));
    }
  }

  Future<void> _syncWorkoutReminders() async {
    final workouts = await repository.fetchWorkouts();
    final logs = await repository.fetchAllLogs();
    final legacyCompleted = NotificationPlanner.isWorkoutCompletedForDate(
      workouts,
      logs,
      DateTime.now(),
    );
    final daily = await repository.fetchAllDailyWorkouts();
    final todayKey = WorkoutAnalytics.formatKey(DateTime.now());
    final dailyCompleted = daily.any(
      (w) =>
          w.workoutDate == todayKey &&
          w.status == DailyWorkoutStatus.completed,
    );
    await NotificationService.instance.syncSingleModule(
      module: NotificationModule.workout,
      isCompletedToday: legacyCompleted || dailyCompleted,
    );
  }
}
