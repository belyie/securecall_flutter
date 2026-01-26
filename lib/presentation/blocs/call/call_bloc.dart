import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/auth/token_manager.dart';
import '../../../core/utils/logger.dart';
import '../../../features/call/webrtc_service.dart' as webrtc;
import 'call_event.dart';
import 'call_state.dart';

/// BLoC for managing call state
class CallBloc extends Bloc<CallEvent, CallState> {
  final webrtc.WebRTCService _webrtcService;
  final SignalingClient _signaling;
  final TokenManager _tokenManager;
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  StreamSubscription<webrtc.CallState>? _webrtcStateSubscription;

  CallBloc({
    required webrtc.WebRTCService webrtcService,
    required SignalingClient signaling,
    required TokenManager tokenManager,
  })  : _webrtcService = webrtcService,
        _signaling = signaling,
        _tokenManager = tokenManager,
        super(const CallState.idle()) {
    on<CallStartRequested>(_onCallStartRequested);
    on<CallAcceptRequested>(_onCallAcceptRequested);
    on<CallRejectRequested>(_onCallRejectRequested);
    on<CallEndRequested>(_onCallEndRequested);
    on<CallIncomingReceived>(_onCallIncomingReceived);
    on<CallStateChanged>(_onCallStateChanged);
    on<CallConnected>(_onCallConnected);
    on<CallEnded>(_onCallEnded);
    on<CallIdle>(_onCallIdle);
    on<CallFailed>(_onCallFailed);

    _initSignaling();
    _initWebRTC();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      if (message.type == SignalingMessageType.callRequest) {
        final payload = message.payload as Map<String, dynamic>?;
        final callType = payload?['call_type'] as String? ?? 'video';
        add(CallIncomingReceived(
          callerId: message.from ?? 'Unknown',
          callerName: message.from,
          isVideo: callType == 'video',
        ));
      }
    });
  }

  void _initWebRTC() {
    // Set auth token
    _tokenManager.getValidToken().then((token) {
      if (token != null) {
        _webrtcService.setAuthToken(token);
      }
    });

    // Listen to WebRTC state changes and dispatch events
    _webrtcStateSubscription = _webrtcService.callState.listen((webrtcState) {
      if (state.peerId != null || webrtcState == webrtc.CallState.failed) {
        switch (webrtcState) {
          case webrtc.CallState.ringing:
            // Already handled
            break;
          case webrtc.CallState.connecting:
            add(CallStateChanged(peerId: state.peerId, isIncoming: state.isIncoming));
            break;
          case webrtc.CallState.connected:
            add(const CallConnected());
            break;
          case webrtc.CallState.ended:
            add(const CallEnded());
            break;
          case webrtc.CallState.failed:
            add(const CallFailed(reason: 'Не удалось установить соединение'));
            break;
          case webrtc.CallState.idle:
            add(const CallIdle());
            break;
        }
      }
    });
  }

  Future<void> _onCallStartRequested(
    CallStartRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      emit(CallState.ringing(
        peerId: event.peerId,
        peerName: event.peerName,
        isVideo: event.isVideo,
        isIncoming: false,
      ));

      await _webrtcService.startCall(event.peerId, event.isVideo);
    } catch (e) {
      AppLogger.error('Failed to start call', e);
      emit(CallState.error('Ошибка при инициации вызова: $e'));
    }
  }

  Future<void> _onCallAcceptRequested(
    CallAcceptRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      if (state.peerId == null) return;

      emit(state.copyWith(status: CallStateStatus.connecting));

      await _webrtcService.acceptCall(event.isVideo);
    } catch (e) {
      AppLogger.error('Failed to accept call', e);
      emit(CallState.error('Ошибка при принятии вызова: $e'));
    }
  }

  void _onCallRejectRequested(
    CallRejectRequested event,
    Emitter<CallState> emit,
  ) {
    _webrtcService.rejectCall();
    emit(const CallState.ended());
  }

  Future<void> _onCallEndRequested(
    CallEndRequested event,
    Emitter<CallState> emit,
  ) async {
    await _webrtcService.endCall();
    emit(const CallState.ended());
  }

  void _onCallIncomingReceived(
    CallIncomingReceived event,
    Emitter<CallState> emit,
  ) {
    emit(CallState.ringing(
      peerId: event.callerId,
      peerName: event.callerName ?? event.callerId,
      isVideo: event.isVideo,
      isIncoming: true,
    ));
  }

  void _onCallStateChanged(
    CallStateChanged event,
    Emitter<CallState> emit,
  ) {
    if (state.peerId != null) {
      emit(state.copyWith(status: CallStateStatus.connecting));
    }
  }

  void _onCallConnected(
    CallConnected event,
    Emitter<CallState> emit,
  ) {
    emit(state.copyWith(status: CallStateStatus.connected));
  }

  void _onCallEnded(
    CallEnded event,
    Emitter<CallState> emit,
  ) {
    emit(const CallState.ended());
  }

  void _onCallIdle(
    CallIdle event,
    Emitter<CallState> emit,
  ) {
    emit(const CallState.idle());
  }

  void _onCallFailed(
    CallFailed event,
    Emitter<CallState> emit,
  ) {
    AppLogger.error('Call failed: ${event.reason}');
    emit(CallState.error(event.reason));
  }

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    _webrtcStateSubscription?.cancel();
    return super.close();
  }
}
