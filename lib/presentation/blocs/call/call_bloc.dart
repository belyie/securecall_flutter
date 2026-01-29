import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../features/call/call_manager.dart' as call_manager;
import '../../../core/utils/logger.dart';
import 'call_event.dart';
import 'call_state.dart';

/// BLoC for managing call UI state
/// Listens to CallManager and transforms states for UI consumption
class CallBloc extends Bloc<CallEvent, CallState> {
  final call_manager.CallManager _callManager;
  StreamSubscription<call_manager.CallState>? _callManagerSubscription;

  CallBloc({
    call_manager.CallManager? callManager,
  })  : _callManager = callManager ?? call_manager.CallManager.instance,
        super(const CallState.idle()) {
    on<CallStartRequested>(_onCallStartRequested);
    on<CallAcceptRequested>(_onCallAcceptRequested);
    on<CallRejectRequested>(_onCallRejectRequested);
    on<CallEndRequested>(_onCallEndRequested);
    on<CallStateUpdated>(_onCallStateUpdated);
    on<CallResetRequested>(_onCallResetRequested);
    on<CallPermissionsRetryRequested>(_onCallPermissionsRetryRequested);

    _subscribeToCallManager();
  }

  void _subscribeToCallManager() {
    _callManagerSubscription = _callManager.stateStream.listen((managerState) {
      add(CallStateUpdated(managerState));
    });
  }

  Future<void> _onCallStartRequested(
    CallStartRequested event,
    Emitter<CallState> emit,
  ) async {
    AppLogger.info('CallBloc: Starting call to ${event.peerId}');
    await _callManager.startCall(
      peerId: event.peerId,
      peerName: event.peerName,
      isVideo: event.isVideo,
    );
  }

  Future<void> _onCallAcceptRequested(
    CallAcceptRequested event,
    Emitter<CallState> emit,
  ) async {
    AppLogger.info('CallBloc: Accepting call');
    await _callManager.acceptCall(isVideo: event.isVideo);
  }

  void _onCallRejectRequested(
    CallRejectRequested event,
    Emitter<CallState> emit,
  ) {
    AppLogger.info('CallBloc: Rejecting call');
    _callManager.rejectCall();
  }

  Future<void> _onCallEndRequested(
    CallEndRequested event,
    Emitter<CallState> emit,
  ) async {
    AppLogger.info('CallBloc: Ending call');
    await _callManager.endCall();
  }

  void _onCallResetRequested(
    CallResetRequested event,
    Emitter<CallState> emit,
  ) {
    AppLogger.info('CallBloc: Resetting to idle');
    _callManager.resetToIdle();
    emit(const CallState.idle());
  }

  Future<void> _onCallPermissionsRetryRequested(
    CallPermissionsRetryRequested event,
    Emitter<CallState> emit,
  ) async {
    AppLogger.info('CallBloc: Retrying permission request');
    await _callManager.retryPermissions();
  }

  void _onCallStateUpdated(
    CallStateUpdated event,
    Emitter<CallState> emit,
  ) {
    final managerState = event.managerState;
    
    // Transform CallManager state to CallBloc state
    final newState = _mapManagerStateToUiState(managerState);
    emit(newState);
  }

  CallState _mapManagerStateToUiState(call_manager.CallState managerState) {
    switch (managerState.status) {
      case call_manager.CallStatus.idle:
        return const CallState.idle();
        
      case call_manager.CallStatus.requestingPermissions:
        return CallState(
          status: CallStateStatus.requestingPermissions,
          peerId: managerState.peerId,
          peerName: managerState.peerName,
          peerUsername: managerState.peerUsername,
          isVideo: managerState.isVideo,
          isIncoming: managerState.isIncoming,
        );
        
      case call_manager.CallStatus.ringing:
        return CallState.ringing(
          peerId: managerState.peerId ?? '',
          peerName: managerState.peerName ?? '',
          peerUsername: managerState.peerUsername,
          isVideo: managerState.isVideo,
          isIncoming: managerState.isIncoming,
        );
        
      case call_manager.CallStatus.connecting:
        return CallState(
          status: CallStateStatus.connecting,
          peerId: managerState.peerId,
          peerName: managerState.peerName,
          peerUsername: managerState.peerUsername,
          isVideo: managerState.isVideo,
          isIncoming: managerState.isIncoming,
        );
        
      case call_manager.CallStatus.connected:
        return CallState(
          status: CallStateStatus.connected,
          peerId: managerState.peerId,
          peerName: managerState.peerName,
          peerUsername: managerState.peerUsername,
          isVideo: managerState.isVideo,
          isIncoming: managerState.isIncoming,
        );
        
      case call_manager.CallStatus.ended:
        return const CallState.ended();
        
      case call_manager.CallStatus.failed:
        return CallState.error(
          managerState.errorMessage ?? 'Ошибка соединения',
        );
        
      case call_manager.CallStatus.permissionDenied:
        return CallState.permissionDenied(
          message: managerState.errorMessage ?? 'Разрешение не предоставлено',
          permanentlyDenied: managerState.permissionPermanentlyDenied,
        );
    }
  }

  /// Open app settings for permissions
  Future<bool> openAppSettings() async {
    return await _callManager.openAppSettings();
  }

  /// Get CallManager for direct access (e.g., media controls, streams)
  call_manager.CallManager get callManager => _callManager;

  @override
  Future<void> close() {
    _callManagerSubscription?.cancel();
    return super.close();
  }
}
