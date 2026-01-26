import 'package:equatable/equatable.dart';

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

/// Incoming call received
class CallIncomingReceived extends CallEvent {
  final String callerId;
  final String? callerName;
  final bool isVideo;

  const CallIncomingReceived({
    required this.callerId,
    this.callerName,
    required this.isVideo,
  });

  @override
  List<Object?> get props => [callerId, callerName, isVideo];
}

/// Call state changed (connecting)
class CallStateChanged extends CallEvent {
  final String? peerId;
  final bool isIncoming;

  const CallStateChanged({
    this.peerId,
    this.isIncoming = false,
  });

  @override
  List<Object?> get props => [peerId, isIncoming];
}

/// WebRTC call connected
class CallConnected extends CallEvent {
  const CallConnected();
}

/// WebRTC call ended
class CallEnded extends CallEvent {
  const CallEnded();
}

/// WebRTC call idle
class CallIdle extends CallEvent {
  const CallIdle();
}

/// WebRTC call failed
class CallFailed extends CallEvent {
  final String reason;

  const CallFailed({required this.reason});

  @override
  List<Object?> get props => [reason];
}
