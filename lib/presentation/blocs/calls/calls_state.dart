import 'package:equatable/equatable.dart';
import '../../../domain/entities/call_entity.dart';

/// States for Calls BLoC
class CallsState extends Equatable {
  final CallsStatus status;
  final List<CallEntity> calls;
  final String? errorMessage;

  const CallsState({
    this.status = CallsStatus.initial,
    this.calls = const [],
    this.errorMessage,
  });

  const CallsState.initial() : this();

  const CallsState.loading() : this(status: CallsStatus.loading);

  const CallsState.loaded(List<CallEntity> calls)
      : this(status: CallsStatus.loaded, calls: calls);

  const CallsState.error(String message)
      : this(status: CallsStatus.error, errorMessage: message);

  @override
  List<Object?> get props => [status, calls, errorMessage];
}

enum CallsStatus {
  initial,
  loading,
  loaded,
  error,
}
