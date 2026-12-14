import 'package:bloc/bloc.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

sealed class RecycleBinEvent {
  const RecycleBinEvent();
}

class LoadRecycleBinEvent extends RecycleBinEvent {
  final RecycleBinItemType? filterType;
  const LoadRecycleBinEvent({this.filterType});
}

class RestoreRecycleBinItemEvent extends RecycleBinEvent {
  final RecycleBinItem item;
  const RestoreRecycleBinItemEvent(this.item);
}

class DeletePermanentlyEvent extends RecycleBinEvent {
  final int binId;
  const DeletePermanentlyEvent(this.binId);
}

class EmptyRecycleBinEvent extends RecycleBinEvent {
  final RecycleBinItemType? type;
  const EmptyRecycleBinEvent({this.type});
}

sealed class RecycleBinState {
  const RecycleBinState();
}

class RecycleBinInitial extends RecycleBinState {
  const RecycleBinInitial();
}

class RecycleBinLoading extends RecycleBinState {
  const RecycleBinLoading();
}

class RecycleBinLoaded extends RecycleBinState {
  final List<RecycleBinItem> items;
  final RecycleBinItemType? activeFilter;
  final String message;
  final RecycleBinItemType? lastRestoredType;

  const RecycleBinLoaded({
    required this.items,
    this.activeFilter,
    this.message = '',
    this.lastRestoredType,
  });
}

class RecycleBinError extends RecycleBinState {
  final String message;
  const RecycleBinError(this.message);
}

class RecycleBinBloc extends Bloc<RecycleBinEvent, RecycleBinState> {
  final RecycleBinRepository repository;
  RecycleBinItemType? _activeFilter;

  RecycleBinBloc(this.repository) : super(const RecycleBinInitial()) {
    on<LoadRecycleBinEvent>(_onLoad);
    on<RestoreRecycleBinItemEvent>(_onRestore);
    on<DeletePermanentlyEvent>(_onDeletePermanently);
    on<EmptyRecycleBinEvent>(_onEmptyBin);
  }

  Future<void> _emitLatest(
    Emitter<RecycleBinState> emit, {
    String message = '',
    RecycleBinItemType? lastRestoredType,
  }) async {
    final items = await repository.fetchItems(filterType: _activeFilter);
    emit(
      RecycleBinLoaded(
        items: items,
        activeFilter: _activeFilter,
        message: message,
        lastRestoredType: lastRestoredType,
      ),
    );
  }

  Future<void> _onLoad(
    LoadRecycleBinEvent event,
    Emitter<RecycleBinState> emit,
  ) async {
    _activeFilter = event.filterType;
    if (state is RecycleBinInitial) {
      emit(const RecycleBinLoading());
    }
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(RecycleBinError('Failed to load Recycle Bin: $e'));
    }
  }

  Future<void> _onRestore(
    RestoreRecycleBinItemEvent event,
    Emitter<RecycleBinState> emit,
  ) async {
    try {
      await repository.restoreItem(event.item);
      await _emitLatest(
        emit,
        message: '${event.item.type.label} restored',
        lastRestoredType: event.item.type,
      );
    } catch (e) {
      emit(RecycleBinError('Failed to restore item: $e'));
    }
  }

  Future<void> _onDeletePermanently(
    DeletePermanentlyEvent event,
    Emitter<RecycleBinState> emit,
  ) async {
    try {
      await repository.deletePermanently(event.binId);
      await _emitLatest(emit, message: 'Deleted permanently');
    } catch (e) {
      emit(RecycleBinError('Failed to delete item: $e'));
    }
  }

  Future<void> _onEmptyBin(
    EmptyRecycleBinEvent event,
    Emitter<RecycleBinState> emit,
  ) async {
    try {
      await repository.emptyBin(type: event.type);
      await _emitLatest(emit, message: 'Recycle Bin emptied');
    } catch (e) {
      emit(RecycleBinError('Failed to empty Recycle Bin: $e'));
    }
  }
}
