import 'package:equatable/equatable.dart';
import '../../../features/call/webrtc_service.dart';

/// States for Call BLoC
class CallState extends Equatable {
  final CallStateStatus status;
  final String? peerId;
  final String? peerName;
  final bool isVideo;
  final bool isIncoming;
  final String? errorMessage;

  const CallState({
    this.status = CallStateStatus.idle,
    this.peerId,
    this.peerName,
    this.isVideo = false,
    this.isIncoming = false,
    this.errorMessage,
  });

  const CallState.idle()
      : this(status: CallStateStatus.idle);

  const CallState.ringing({
    required String peerId,
    required String peerName,
    required bool isVideo,
    required bool isIncoming,
  }) : this(
          status: CallStateStatus.ringing,
          peerId: peerId,
          peerName: peerName,
          isVideo: isVideo,
          isIncoming: isIncoming,
        );

  const CallState.connecting({
    required String peerId,
    required String peerName,
    required bool isVideo,
  }) : this(
          status: CallStateStatus.connecting,
          peerId: peerId,
          peerName: peerName,
          isVideo: isVideo,
        );

  const CallState.connected({
    required String peerId,
    required String peerName,
    required bool isVideo,
  }) : this(
          status: CallStateStatus.connected,
          peerId: peerId,
          peerName: peerName,
          isVideo: isVideo,
        );

  const CallState.ended() : this(status: CallStateStatus.ended);

  const CallState.error(String message)
      : this(
          status: CallStateStatus.error,
          errorMessage: message,
        );

  CallState copyWith({
    CallStateStatus? status,
    String? peerId,
    String? peerName,
    bool? isVideo,
    bool? isIncoming,
    String? errorMessage,
  }) {
    return CallState(
      status: status ?? this.status,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      isVideo: isVideo ?? this.isVideo,
      isIncoming: isIncoming ?? this.isIncoming,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, peerId, peerName, isVideo, isIncoming, errorMessage];
}

enum CallStateStatus {
  idle,
  ringing,
  connecting,
  connected,
  ended,
  error,
}
