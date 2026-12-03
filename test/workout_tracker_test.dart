import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_tracker_models.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/SCREENS/workout_page.dart';

class _FakeWorkoutRepository extends WorkoutRepository {
  final List<DailyWorkout> _dailyWorkouts = [
    const DailyWorkout(
      id: 10,
      workoutDate: '2026-12-02',
      notes: '',
      status: DailyWorkoutStatus.completed,
      createdAt: '2026-12-02T08:00:00',
      updatedAt: '2026-12-02T09:00:00',
      details: [
        WorkoutDetailItem(
          id: 100,
          workoutId: 10,
          exerciseId: 1,
          exerciseName: 'Jumping Jacks',
          exerciseCategory: 'Cardio',
          sets: 1,
          reps: 100,
          weight: 0,
          measurementType: ExerciseMeasurementType.reps,
          targetValue: 100,
          completedValue: 100,
          isCompleted: true,
          isSkipped: false,
          createdAt: '2026-12-02T08:00:00',
        ),
      ],
    ),
  ];

  @override
  Future<List<WorkoutModel>> fetchWorkouts() async => const [];

  @override
  Future<List<WorkoutLogModel>> fetchAllLogs() async => const [];

  @override
  Future<List<ExerciseItem>> fetchExercises() async => const [];

  @override
  Future<List<DailyWorkout>> fetchAllDailyWorkouts() async =>
      List.of(_dailyWorkouts);
}

void main() {
  group('WorkoutDetailItem measurement formatting & progress', () {
    test('formats Jumping Jacks, Running, Plank, and Weight Lifting cleanly',
        () {
      const jacks = WorkoutDetailItem(
        id: 1,
        workoutId: 1,
        exerciseId: 1,
        exerciseName: 'Jumping Jacks',
        exerciseCategory: 'Cardio',
        sets: 1,
        reps: 100,
        weight: 0,
        measurementType: ExerciseMeasurementType.reps,
        targetValue: 100,
        completedValue: 60,
        isCompleted: false,
        isSkipped: false,
        createdAt: '',
      );
      expect(jacks.targetSummary, '100 repetitions');
      expect(jacks.completedSummary, '60 / 100 reps');
      expect(jacks.progressRatio, closeTo(0.6, 0.01));

      const run = WorkoutDetailItem(
        id: 2,
        workoutId: 1,
        exerciseId: 2,
        exerciseName: 'Running',
        exerciseCategory: 'Cardio',
        sets: 1,
        reps: 1,
        weight: 0,
        measurementType: ExerciseMeasurementType.distanceKm,
        targetValue: 2,
        completedValue: 1.5,
        isCompleted: false,
        isSkipped: false,
        createdAt: '',
      );
      expect(run.targetSummary, '2 km');
      expect(run.completedSummary, '1.5 / 2 km');

      const plank = WorkoutDetailItem(
        id: 3,
        workoutId: 1,
        exerciseId: 3,
        exerciseName: 'Plank',
        exerciseCategory: 'Abs',
        sets: 1,
        reps: 60,
        weight: 0,
        measurementType: ExerciseMeasurementType.durationSec,
        targetValue: 60,
        completedValue: 45,
        isCompleted: false,
        isSkipped: false,
        createdAt: '',
      );
      expect(plank.targetSummary, '60 seconds');
      expect(plank.completedSummary, '45 / 60 seconds');

      const lift = WorkoutDetailItem(
        id: 4,
        workoutId: 1,
        exerciseId: 4,
        exerciseName: 'Weight Lifting',
        exerciseCategory: 'Chest',
        sets: 3,
        reps: 12,
        weight: 10,
        measurementType: ExerciseMeasurementType.setsReps,
        targetValue: 3,
        completedValue: 2,
        isCompleted: false,
        isSkipped: false,
        createdAt: '',
      );
      expect(lift.targetSummary, '3 sets × 12 reps • 10 kg');
      expect(lift.completedSummary, '2 / 3 sets (1 remaining)');
    });
  });

  group('Simplified WorkoutPage UI', () {
    testWidgets('renders Today & History, Add Exercise 2-step flow',
        (tester) async {
      final repo = _FakeWorkoutRepository();
      final bloc = WorkoutBloc(repo);

      await tester.pumpWidget(
        BlocProvider<WorkoutBloc>(
          create: (_) => bloc,
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const WorkoutPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Today'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text("Today's Workout"), findsOneWidget);
      expect(find.text('Add Exercise'), findsOneWidget);

      await tester.tap(find.text('Add Exercise'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Select Exercise'), findsOneWidget);
      expect(find.text('Jumping Jacks'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Custom Exercise'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Custom Exercise'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Jumping Jacks'),
        -150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Jumping Jacks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Target Repetitions'), findsOneWidget);
      expect(find.text('Save Exercise'), findsOneWidget);

      // Dismiss sheet and check History tab
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.text('History'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('100 / 100 reps'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 15)));
  });
}
