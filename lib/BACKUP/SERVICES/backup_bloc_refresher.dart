import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/DIARY/BLOC/diary_bloc.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

/// Reloads all feature BLoCs and resynchronizes scheduled notifications
/// after a backup has been restored.
Future<void> refreshAllDataAfterRestore(BuildContext context) async {
  final now = DateTime.now();
  context.read<CategoryBloc>().add(const FetchCategory());
  context.read<ExpenseBloc>().add(
        ExpenseEvent.fetchExpense(
          DateFormat('MMM').format(now),
          DateFormat('yyyy').format(now),
          DateFormat('MMM dd yyyy').format(now),
          false,
        ),
      );
  context.read<BudgetBloc>().add(const BudgetEvent.fetchBudget());
  context.read<WorkoutBloc>().add(const LoadWorkoutsEvent());
  context.read<NoteBloc>().add(const LoadNotesEvent());
  context.read<ReminderBloc>().add(const LoadRemindersEvent());
  context.read<DiaryBloc>().add(SelectDiaryDateEvent(now));

  final expenseRepo = context.read<ExpenseRepository>();
  final workoutRepo = context.read<WorkoutRepository>();
  final diaryRepo = context.read<DiaryRepository>();
  final noteRepo = context.read<NoteRepository>();
  final reminderRepo = context.read<ReminderRepository>();

  await NotificationService.instance.syncAllReminders(
    expenseRepo: expenseRepo,
    workoutRepo: workoutRepo,
    diaryRepo: diaryRepo,
    noteRepo: noteRepo,
  );
  try {
    final reminders = await reminderRepo.fetchReminders();
    await NotificationService.instance.syncPersonalReminders(reminders);
  } catch (_) {}
}
