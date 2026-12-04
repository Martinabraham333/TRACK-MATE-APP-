part of 'expense_bloc.dart';

@freezed
class ExpenseEvent with _$ExpenseEvent {
  const factory ExpenseEvent.addExpense(
    expense,
    date,
    category,
    category_id,
    note, {
    @Default('') String title,
    int? accountId,
  }) = AddExpense;
  const factory ExpenseEvent.fetchExpense(FilterMonth,FilterYear,day,pdfLoading) = FetchExpense;
  const factory ExpenseEvent.updateExpense(
    expense,
    date,
    expense_Id,
    category_id,
    note, {
    @Default('') String title,
    int? accountId,
  }) = UpdateExpense;
  const factory ExpenseEvent.deleteExpense(expense_Id) = DeleteExpense;
  const factory ExpenseEvent.filterExpense(Month,Year,pdfLoading) = FilterExpense;
  const factory ExpenseEvent.filterExpenseByDate(date) = FilterExpenseByDate;
  const factory ExpenseEvent.filterExpenseByRange(
    DateTime start,
    DateTime end,
  ) = FilterExpenseByRange;
}