import 'package:bloc/bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/account_repository.dart';

sealed class AccountEvent {
  const AccountEvent();
}

class LoadAccountsEvent extends AccountEvent {
  const LoadAccountsEvent();
}

class AddAccountEvent extends AccountEvent {
  final String name;
  final String type;
  final double openingBalance;

  const AddAccountEvent({
    required this.name,
    required this.type,
    this.openingBalance = 0.0,
  });
}

class UpdateAccountEvent extends AccountEvent {
  final int id;
  final String name;
  final String type;
  final double openingBalance;

  const UpdateAccountEvent({
    required this.id,
    required this.name,
    required this.type,
    required this.openingBalance,
  });
}

class DeleteAccountEvent extends AccountEvent {
  final int id;
  final int? reassignToAccountId;

  const DeleteAccountEvent({
    required this.id,
    this.reassignToAccountId,
  });
}

class AssignLegacyTransactionsEvent extends AccountEvent {
  final int accountId;
  const AssignLegacyTransactionsEvent(this.accountId);
}

sealed class AccountState {
  const AccountState();
}

class AccountInitial extends AccountState {
  const AccountInitial();
}

class AccountLoading extends AccountState {
  const AccountLoading();
}

class AccountLoaded extends AccountState {
  final List<AccountModel> accounts;
  final double totalAvailableBalance;
  final double totalRecordedIncome;
  final double totalRecordedExpenses;
  final int unassignedIncomeCount;
  final int unassignedExpenseCount;
  final String message;

  const AccountLoaded({
    required this.accounts,
    required this.totalAvailableBalance,
    required this.totalRecordedIncome,
    required this.totalRecordedExpenses,
    required this.unassignedIncomeCount,
    required this.unassignedExpenseCount,
    this.message = '',
  });

  bool get hasUnassignedTransactions =>
      unassignedIncomeCount > 0 || unassignedExpenseCount > 0;
}

class AccountError extends AccountState {
  final String message;
  const AccountError(this.message);
}

class AccountBloc extends Bloc<AccountEvent, AccountState> {
  final AccountRepository repository;

  AccountBloc(this.repository) : super(const AccountInitial()) {
    on<LoadAccountsEvent>(_onLoad);
    on<AddAccountEvent>(_onAdd);
    on<UpdateAccountEvent>(_onUpdate);
    on<DeleteAccountEvent>(_onDelete);
    on<AssignLegacyTransactionsEvent>(_onAssignLegacy);
  }

  Future<void> _emitSnapshot(
    Emitter<AccountState> emit, {
    String message = '',
  }) async {
    final snapshot = await repository.fetchSummarySnapshot();
    emit(
      AccountLoaded(
        accounts: snapshot.accounts,
        totalAvailableBalance: snapshot.totalAvailableBalance,
        totalRecordedIncome: snapshot.totalRecordedIncome,
        totalRecordedExpenses: snapshot.totalRecordedExpenses,
        unassignedIncomeCount: snapshot.unassignedIncomeCount,
        unassignedExpenseCount: snapshot.unassignedExpenseCount,
        message: message,
      ),
    );
  }

  Future<void> _onLoad(
    LoadAccountsEvent event,
    Emitter<AccountState> emit,
  ) async {
    if (state is AccountInitial) {
      emit(const AccountLoading());
    }
    try {
      await _emitSnapshot(emit);
    } catch (e) {
      emit(AccountError('Failed to load accounts: $e'));
    }
  }

  Future<void> _onAdd(
    AddAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    try {
      await repository.createAccount(
        name: event.name,
        type: event.type,
        openingBalance: event.openingBalance,
      );
      await _emitSnapshot(emit, message: 'Account created');
    } catch (e) {
      emit(AccountError('Failed to create account: $e'));
    }
  }

  Future<void> _onUpdate(
    UpdateAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    try {
      await repository.updateAccount(
        id: event.id,
        name: event.name,
        type: event.type,
        openingBalance: event.openingBalance,
      );
      await _emitSnapshot(emit, message: 'Account updated');
    } catch (e) {
      emit(AccountError('Failed to update account: $e'));
    }
  }

  Future<void> _onDelete(
    DeleteAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    try {
      await repository.deleteAccountSafe(
        id: event.id,
        reassignToAccountId: event.reassignToAccountId,
      );
      await _emitSnapshot(emit, message: 'Account deleted');
    } catch (e) {
      emit(AccountError('$e'));
    }
  }

  Future<void> _onAssignLegacy(
    AssignLegacyTransactionsEvent event,
    Emitter<AccountState> emit,
  ) async {
    try {
      await repository.assignLegacyTransactionsToAccount(event.accountId);
      await _emitSnapshot(
        emit,
        message: 'Existing transactions assigned to account',
      );
    } catch (e) {
      emit(AccountError('Failed to assign transactions: $e'));
    }
  }
}
