import 'package:equatable/equatable.dart';

/// Events for Calls BLoC
abstract class CallsEvent extends Equatable {
  const CallsEvent();

  @override
  List<Object?> get props => [];
}

/// Load call history
class CallsLoadRequested extends CallsEvent {
  const CallsLoadRequested();
}

/// Refresh call history
class CallsRefreshRequested extends CallsEvent {
  const CallsRefreshRequested();
}
