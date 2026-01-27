import 'package:equatable/equatable.dart';
import '../../../features/call/call_manager.dart' as call_manager;

/// Events for Call BLoC
abstract class CallEvent extends Equatable {
  const CallEvent();

  @override
  List<Object?> get props => [];
}

/// Start an outgoing call
class CallStartRequested extends CallEvent {
  final String peerId;
  final String peerName;
  final bool isVideo;

  const CallStartRequested({
    required this.peerId,
    required this.peerName,
    required this.isVideo,
  });

  @override
  List<Object?> get props => [peerId, peerName, isVideo];
}

/// Accept an incoming call
class CallAcceptRequested extends CallEvent {
  final bool isVideo;

  const CallAcceptRequested({required this.isVideo});

  @override
  List<Object?> get props => [isVideo];
}

/// Reject an incoming call
class CallRejectRequested extends CallEvent {
  const CallRejectRequested();
}

/// End the current call
class CallEndRequested extends CallEvent {
  const CallEndRequested();
}

/// Reset call state to idle
class CallResetRequested extends CallEvent {
  const CallResetRequested();
}

/// Request permissions again (retry after denial)
class CallPermissionsRetryRequested extends CallEvent {
  const CallPermissionsRetryRequested();
}

/// Internal event: CallManager state updated
class CallStateUpdated extends CallEvent {
  final call_manager.CallState managerState;

  const CallStateUpdated(this.managerState);

  @override
  List<Object?> get props => [managerState];
}
