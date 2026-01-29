import 'package:equatable/equatable.dart';

/// UI States for Call BLoC
class CallState extends Equatable {
  final CallStateStatus status;
  final String? peerId;
  final String? peerName;
  final String? peerUsername;
  final bool isVideo;
  final bool isIncoming;
  final String? errorMessage;
  final bool permissionPermanentlyDenied;

  const CallState({
    this.status = CallStateStatus.idle,
    this.peerId,
    this.peerName,
    this.peerUsername,
    this.isVideo = false,
    this.isIncoming = false,
    this.errorMessage,
    this.permissionPermanentlyDenied = false,
  });

  const CallState.idle()
      : this(status: CallStateStatus.idle);

  const CallState.ringing({
    required String peerId,
    required String peerName,
    String? peerUsername,
    required bool isVideo,
    required bool isIncoming,
  }) : this(
          status: CallStateStatus.ringing,
          peerId: peerId,
          peerName: peerName,
          peerUsername: peerUsername,
          isVideo: isVideo,
          isIncoming: isIncoming,
        );

  const CallState.connecting({
    required String peerId,
    required String peerName,
    String? peerUsername,
    required bool isVideo,
  }) : this(
          status: CallStateStatus.connecting,
          peerId: peerId,
          peerName: peerName,
          peerUsername: peerUsername,
          isVideo: isVideo,
        );

  const CallState.connected({
    required String peerId,
    required String peerName,
    String? peerUsername,
    required bool isVideo,
  }) : this(
          status: CallStateStatus.connected,
          peerId: peerId,
          peerName: peerName,
          peerUsername: peerUsername,
          isVideo: isVideo,
        );

  const CallState.ended() : this(status: CallStateStatus.ended);

  const CallState.error(String message)
      : this(
          status: CallStateStatus.error,
          errorMessage: message,
        );

  const CallState.permissionDenied({
    required String message,
    required bool permanentlyDenied,
  }) : this(
          status: CallStateStatus.permissionDenied,
          errorMessage: message,
          permissionPermanentlyDenied: permanentlyDenied,
        );

  CallState copyWith({
    CallStateStatus? status,
    String? peerId,
    String? peerName,
    String? peerUsername,
    bool? isVideo,
    bool? isIncoming,
    String? errorMessage,
    bool? permissionPermanentlyDenied,
  }) {
    return CallState(
      status: status ?? this.status,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      peerUsername: peerUsername ?? this.peerUsername,
      isVideo: isVideo ?? this.isVideo,
      isIncoming: isIncoming ?? this.isIncoming,
      errorMessage: errorMessage ?? this.errorMessage,
      permissionPermanentlyDenied: permissionPermanentlyDenied ?? this.permissionPermanentlyDenied,
    );
  }

  @override
  List<Object?> get props => [
        status,
        peerId,
        peerName,
        peerUsername,
        isVideo,
        isIncoming,
        errorMessage,
        permissionPermanentlyDenied,
      ];
}

enum CallStateStatus {
  idle,
  requestingPermissions,
  ringing,
  connecting,
  connected,
  ended,
  error,
  permissionDenied,
}
