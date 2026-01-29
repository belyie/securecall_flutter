import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../core/utils/logger.dart';
import '../../../domain/usecases/message/get_call_history_usecase.dart';
import 'calls_event.dart';
import 'calls_state.dart';

/// BLoC for call history - depends only on use case (SRP, DIP)
class CallsBloc extends Bloc<CallsEvent, CallsState> {
  final GetCallHistoryUseCase _getCallHistoryUseCase;

  CallsBloc({
    required GetCallHistoryUseCase getCallHistoryUseCase,
  })  : _getCallHistoryUseCase = getCallHistoryUseCase,
        super(const CallsState.initial()) {
    on<CallsLoadRequested>(_onLoadRequested);
    on<CallsRefreshRequested>(_onRefreshRequested);
  }

  Future<void> _onLoadRequested(
    CallsLoadRequested event,
    Emitter<CallsState> emit,
  ) async {
    emit(const CallsState.loading());
    final result = await _getCallHistoryUseCase(const GetCallHistoryParams(limit: 50));
    result.fold(
      (failure) {
        if (!emit.isDone) {
          AppLogger.error('Failed to load call history', failure);
          emit(CallsState.error(ErrorFormatter.format(failure.message)));
        }
      },
      (calls) {
        if (!emit.isDone) emit(CallsState.loaded(calls));
      },
    );
  }

  Future<void> _onRefreshRequested(
    CallsRefreshRequested event,
    Emitter<CallsState> emit,
  ) async {
    final result = await _getCallHistoryUseCase(const GetCallHistoryParams(limit: 50));
    result.fold(
      (failure) {
        AppLogger.error('Failed to refresh call history', failure);
        if (!emit.isDone) emit(CallsState.loaded(state.calls));
      },
      (calls) {
        if (!emit.isDone) emit(CallsState.loaded(calls));
      },
    );
  }
}
