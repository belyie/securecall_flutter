import 'dart:async';
import 'dart:convert';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../../core/network/signaling_client.dart';
import '../../core/services/permission_service.dart';
import '../../core/utils/logger.dart';

/// Call state enum
enum CallStatus {
  idle,
  requestingPermissions,
  ringing,
  connecting,
  connected,
  ended,
  failed,
  permissionDenied,
}

/// ICE connection quality
enum IceConnectionQuality {
  unknown,
  checking,
  connected,
  completed,
  disconnected,
  failed,
}

/// Represents the current call state
class CallState {
  final CallStatus status;
  final String? peerId;
  final String? peerName;
  final String? peerUsername;
  final bool isVideo;
  final bool isIncoming;
  final bool isEncrypted;
  final bool isMuted;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final IceConnectionQuality iceQuality;
  final String? errorMessage;
  final bool permissionPermanentlyDenied;
  final Duration callDuration;

  const CallState({
    this.status = CallStatus.idle,
    this.peerId,
    this.peerName,
    this.peerUsername,
    this.isVideo = false,
    this.isIncoming = false,
    this.isEncrypted = false,
    this.isMuted = false,
    this.isCameraOff = false,
    this.isSpeakerOn = true,
    this.iceQuality = IceConnectionQuality.unknown,
    this.errorMessage,
    this.permissionPermanentlyDenied = false,
    this.callDuration = Duration.zero,
  });

  CallState copyWith({
    CallStatus? status,
    String? peerId,
    String? peerName,
    String? peerUsername,
    bool? isVideo,
    bool? isIncoming,
    bool? isEncrypted,
    bool? isMuted,
    bool? isCameraOff,
    bool? isSpeakerOn,
    IceConnectionQuality? iceQuality,
    String? errorMessage,
    bool? permissionPermanentlyDenied,
    Duration? callDuration,
  }) {
    return CallState(
      status: status ?? this.status,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      peerUsername: peerUsername ?? this.peerUsername,
      isVideo: isVideo ?? this.isVideo,
      isIncoming: isIncoming ?? this.isIncoming,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      isMuted: isMuted ?? this.isMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      iceQuality: iceQuality ?? this.iceQuality,
      errorMessage: errorMessage ?? this.errorMessage,
      permissionPermanentlyDenied: permissionPermanentlyDenied ?? this.permissionPermanentlyDenied,
      callDuration: callDuration ?? this.callDuration,
    );
  }

  static const idle = CallState();

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CallState &&
        other.status == status &&
        other.peerId == peerId &&
        other.peerName == peerName &&
        other.peerUsername == peerUsername &&
        other.isVideo == isVideo &&
        other.isIncoming == isIncoming &&
        other.isEncrypted == isEncrypted &&
        other.isMuted == isMuted &&
        other.isCameraOff == isCameraOff &&
        other.isSpeakerOn == isSpeakerOn &&
        other.iceQuality == iceQuality &&
        other.errorMessage == errorMessage &&
        other.permissionPermanentlyDenied == permissionPermanentlyDenied &&
        other.callDuration == callDuration;
  }

  @override
  int get hashCode => Object.hash(
        status,
        peerId,
        peerName,
        peerUsername,
        isVideo,
        isIncoming,
        isEncrypted,
        isMuted,
        isSpeakerOn,
        isCameraOff,
        iceQuality,
        errorMessage,
        permissionPermanentlyDenied,
        callDuration,
      );
}

/// Singleton manager for all call-related functionality
/// Combines WebRTC, signaling, permissions, and state management
class CallManager {
  // Singleton instance
  static CallManager? _instance;
  
  // Dependencies
  late final SignalingClient _signaling;
  late final PermissionService _permissionService;
  String? _authToken;
  
  // WebRTC resources
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  
  // Stream controllers
  final _stateController = StreamController<CallState>.broadcast();
  final _localStreamController = StreamController<MediaStream>.broadcast();
  final _remoteStreamController = StreamController<MediaStream>.broadcast();
  
  // Call duration timer
  Timer? _durationTimer;
  /// Timeout when stuck in "Connecting" (ICE never reaches Connected).
  Timer? _connectingTimeoutTimer;
  static const _connectingTimeoutDuration = Duration(seconds: 20);
  
  // Current state
  CallState _state = CallState.idle;
  
  // ICE restart tracking
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 3;
  
  /// ICE candidates received before [setRemoteDescription]. Must add only after.
  final List<Map<String, dynamic>> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;
  
  // Signaling subscription
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  /// Ensures signaling messages (offer/answer/candidate) are processed strictly one-by-one.
  Future<void> _signalingSerial = Future.value();
  
  // Private constructor
  CallManager._();
  
  /// Get the singleton instance
  static CallManager get instance {
    _instance ??= CallManager._();
    return _instance!;
  }
  
  /// Initialize the CallManager with dependencies
  void initialize({
    required SignalingClient signaling,
    required PermissionService permissionService,
  }) {
    _signaling = signaling;
    _permissionService = permissionService;
    _subscribeToSignaling();
    AppLogger.info('CallManager initialized');
  }
  
  /// Set auth token for ICE server requests
  void setAuthToken(String? token) {
    _authToken = token;
  }

  /// Clear auth token (e.g. on logout)
  void clearAuthToken() {
    _authToken = null;
  }
  
  // Public streams
  Stream<CallState> get stateStream => _stateController.stream;
  Stream<MediaStream> get localStream => _localStreamController.stream;
  Stream<MediaStream> get remoteStream => _remoteStreamController.stream;
  
  // Current state getter
  CallState get state => _state;
  
  // Media stream getters for UI
  MediaStream? get currentLocalStream => _localStream;
  MediaStream? get currentRemoteStream => _remoteStream;
  
  void _subscribeToSignaling() {
    _signalingSubscription?.cancel();
    _signalingSubscription = _signaling.messages.listen(_handleSignalingMessage);
  }
  
  /// Process one signaling message. Always chain via [_signalingSerial] so
  /// offer/answer/candidate are handled strictly sequentially (avoids adding
  /// candidates before remote description is set).
  void _handleSignalingMessage(SignalingMessage message) {
    final prev = _signalingSerial;
    _signalingSerial = prev.then((_) => _processSignalingMessage(message));
  }
  
  Future<void> _processSignalingMessage(SignalingMessage message) async {
    try {
      switch (message.type) {
        case SignalingMessageType.callRequest:
          await _handleIncomingCall(message);
          break;
        case SignalingMessageType.callAccept:
          await _handleCallAccepted(message);
          break;
        case SignalingMessageType.callReject:
          _handleCallRejected(message);
          break;
        case SignalingMessageType.callEnd:
          await _handleCallEnded(message);
          break;
        case SignalingMessageType.offer:
          await _handleOffer(message);
          break;
        case SignalingMessageType.answer:
          await _handleAnswer(message);
          break;
        case SignalingMessageType.candidate:
          await _handleCandidate(message);
          break;
        default:
          break;
      }
    } catch (e) {
      AppLogger.warning('Signaling handler error: $e');
    }
  }
  
  Future<void> _handleIncomingCall(SignalingMessage message) async {
    final from = message.from ?? '';
    final isMutualCall = _state.status == CallStatus.ringing &&
        !_state.isIncoming &&
        _state.peerId == from;
    if (isMutualCall) {
      await _cleanup();
    }
    final payload = message.payload as Map<String, dynamic>?;
    final callType = payload?['call_type'] as String? ?? 'video';
    final callerUsername = payload?['caller_username'] as String?;
    final displayName = callerUsername?.isNotEmpty == true
        ? callerUsername!
        : from;
    _setState(_state.copyWith(
      status: CallStatus.ringing,
      peerId: from,
      peerName: displayName,
      peerUsername: callerUsername,
      isVideo: callType == 'video',
      isIncoming: true,
    ));
  }
  
  Future<void> _handleCallAccepted(SignalingMessage message) async {
    _setState(_state.copyWith(status: CallStatus.connecting));
    await _createOffer();
  }
  
  void _handleCallRejected(SignalingMessage message) {
    _setState(CallState.idle.copyWith(status: CallStatus.ended));
    _cleanup();
  }
  
  Future<void> _handleCallEnded(SignalingMessage message) async {
    _setState(CallState.idle.copyWith(status: CallStatus.ended));
    await _cleanup();
  }
  
  Future<void> _handleOffer(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    final sdp = payload['sdp'] as String;
    AppLogger.info('Setting remote description (offer)');
    await _peerConnection?.setRemoteDescription(
      RTCSessionDescription(sdp, 'offer'),
    );
    _remoteDescriptionSet = true;
    await _drainPendingCandidates();
    await _createAnswer();
  }
  
  Future<void> _handleAnswer(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    final sdp = payload['sdp'] as String;
    AppLogger.info('Setting remote description (answer)');
    await _peerConnection?.setRemoteDescription(
      RTCSessionDescription(sdp, 'answer'),
    );
    _remoteDescriptionSet = true;
    await _drainPendingCandidates();
  }
  
  Future<void> _handleCandidate(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    final candidateStr = payload['candidate'] as String? ?? '';
    if (candidateStr.isEmpty) {
      AppLogger.debug('ICE: skipping empty end-of-candidates');
      return;
    }
    
    if (!_remoteDescriptionSet || _peerConnection == null) {
      _pendingCandidates.add(payload);
      AppLogger.debug('ICE: queued candidate (remote desc not set yet), queue length=${_pendingCandidates.length}');
      return;
    }
    
    try {
      final candidate = RTCIceCandidate(
        candidateStr,
        payload['sdpMid'] as String?,
        payload['sdpMLineIndex'] as int?,
      );
      await _peerConnection!.addCandidate(candidate);
      AppLogger.debug('ICE: added remote candidate');
    } catch (e) {
      AppLogger.warning('ICE: failed to add candidate: $e');
    }
  }
  
  Future<void> _drainPendingCandidates() async {
    if (_pendingCandidates.isEmpty) return;
    AppLogger.info('ICE: draining ${_pendingCandidates.length} queued candidates');
    final copy = List<Map<String, dynamic>>.from(_pendingCandidates);
    _pendingCandidates.clear();
    for (final p in copy) {
      final c = p['candidate'] as String? ?? '';
      if (c.isEmpty) continue;
      try {
        final candidate = RTCIceCandidate(
          c,
          p['sdpMid'] as String?,
          p['sdpMLineIndex'] as int?,
        );
        await _peerConnection?.addCandidate(candidate);
      } catch (e) {
        AppLogger.warning('ICE: failed to add queued candidate: $e');
      }
    }
  }
  
  /// Start an outgoing call
  Future<void> startCall({
    required String peerId,
    required String peerName,
    required bool isVideo,
  }) async {
    AppLogger.info('Starting ${isVideo ? 'video' : 'audio'} call to $peerId');
    
    // Set initial state
    _setState(_state.copyWith(
      status: CallStatus.requestingPermissions,
      peerId: peerId,
      peerName: peerName,
      isVideo: isVideo,
      isIncoming: false,
      isEncrypted: false,
    ));
    
    // Request permissions immediately
    final permissionResult = await _permissionService.requestCallPermissions(
      isVideo: isVideo,
    );
    
    if (!permissionResult.granted) {
      // Permissions not granted - show dialog
      _handlePermissionDenied(permissionResult);
      return;
    }
    
    // Permissions are granted, proceed with call
    AppLogger.info('Permissions granted, starting call');
    _setState(_state.copyWith(status: CallStatus.ringing));
    
    try {
      await _initializeMedia(isVideo);
      await _createPeerConnection();
      _signaling.sendCallRequest(peerId, isVideo ? 'video' : 'audio');
    } catch (e) {
      AppLogger.error('Failed to start call', e);
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Ошибка при инициации вызова: $e',
      ));
      await _cleanup();
    }
  }
  
  /// Accept an incoming call
  Future<void> acceptCall({bool? isVideo}) async {
    if (_state.peerId == null) return;
    
    final useVideo = isVideo ?? _state.isVideo;
    AppLogger.info('Accepting ${useVideo ? 'video' : 'audio'} call from ${_state.peerId}');
    
    _setState(_state.copyWith(status: CallStatus.requestingPermissions));
    
    // Request permissions
    final permissionResult = await _permissionService.requestCallPermissions(
      isVideo: useVideo,
    );
    
    if (!permissionResult.granted) {
      _handlePermissionDenied(permissionResult);
      rejectCall(); // Can't accept without permissions
      return;
    }
    
    AppLogger.info('Permissions granted, accepting call');
    _setState(_state.copyWith(
      status: CallStatus.connecting,
      isVideo: useVideo,
      isEncrypted: false,
    ));
    
    try {
      await _initializeMedia(useVideo);
      await _createPeerConnection();
      _signaling.sendCallAccept(_state.peerId!);
    } catch (e) {
      AppLogger.error('Failed to accept call', e);
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Ошибка при принятии вызова: $e',
      ));
      await _cleanup();
    }
  }
  
  /// Reject an incoming call
  void rejectCall() {
    if (_state.peerId != null) {
      _signaling.sendCallReject(_state.peerId!);
    }
    _setState(CallState.idle.copyWith(status: CallStatus.ended));
    _cleanup();
  }
  
  /// End the current call
  Future<void> endCall() async {
    if (_state.peerId != null) {
      _signaling.sendCallEnd(_state.peerId!);
    }
    _setState(CallState.idle.copyWith(status: CallStatus.ended));
    await _cleanup();
  }
  
  /// Reset to idle state
  void resetToIdle() {
    _setState(CallState.idle);
  }
  
  void _handlePermissionDenied(PermissionResult result) {
    final permissionName = result.deniedPermission == 'microphone'
        ? 'микрофон'
        : 'камеру';
    
    final message = result.permanentlyDenied
        ? 'Доступ к $permissionName запрещён. Откройте настройки приложения для предоставления разрешения.'
        : 'Для звонка необходим доступ к $permissionName';
    
    AppLogger.warning('Permission denied: ${result.deniedPermission} (permanent: ${result.permanentlyDenied})');
    
    _setState(_state.copyWith(
      status: CallStatus.permissionDenied,
      errorMessage: message,
      permissionPermanentlyDenied: result.permanentlyDenied,
    ));
  }
  
  /// Retry requesting permissions after denial (actually request now)
  Future<void> retryPermissions() async {
    if (_state.peerId == null || _state.peerName == null) return;
    
    AppLogger.info('Retrying permission request for ${_state.isVideo ? 'video' : 'audio'} call');
    
    _setState(_state.copyWith(status: CallStatus.requestingPermissions));
    
    // Now actually request permissions (user clicked "Запросить разрешения")
    final permissionResult = await _permissionService.requestCallPermissions(
      isVideo: _state.isVideo,
    );
    
    if (!permissionResult.granted) {
      _handlePermissionDenied(permissionResult);
      return;
    }
    
    AppLogger.info('Permissions granted after retry, starting call');
    _setState(_state.copyWith(status: CallStatus.ringing));
    
    try {
      await _initializeMedia(_state.isVideo);
      await _createPeerConnection();
      if (_state.peerId != null) {
        _signaling.sendCallRequest(_state.peerId!, _state.isVideo ? 'video' : 'audio');
      }
    } catch (e) {
      AppLogger.error('Failed to start call after permission retry', e);
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Ошибка при инициации вызова: $e',
      ));
      await _cleanup();
    }
  }
  
  /// Open app settings for permissions
  Future<bool> openAppSettings() async {
    return await _permissionService.openSettings();
  }
  
  // Media controls
  void toggleMute() {
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = !track.enabled;
    });
    _setState(_state.copyWith(isMuted: !_state.isMuted));
  }
  
  void toggleCamera() {
    _localStream?.getVideoTracks().forEach((track) {
      track.enabled = !track.enabled;
    });
    _setState(_state.copyWith(isCameraOff: !_state.isCameraOff));
  }
  
  Future<void> switchCamera() async {
    final videoTrack = _localStream?.getVideoTracks().firstOrNull;
    if (videoTrack != null) {
      await Helper.switchCamera(videoTrack);
    }
  }
  
  /// Toggle speaker (speakerphone) on/off
  Future<void> toggleSpeaker() async {
    final newSpeakerState = !_state.isSpeakerOn;
    try {
      await Helper.setSpeakerphoneOn(newSpeakerState);
      _setState(_state.copyWith(isSpeakerOn: newSpeakerState));
      AppLogger.info('Speaker ${newSpeakerState ? 'enabled' : 'disabled'}');
    } catch (e) {
      AppLogger.error('Failed to toggle speaker', e);
    }
  }
  
  /// Set speaker state explicitly
  Future<void> setSpeaker(bool enabled) async {
    try {
      await Helper.setSpeakerphoneOn(enabled);
      _setState(_state.copyWith(isSpeakerOn: enabled));
    } catch (e) {
      AppLogger.error('Failed to set speaker', e);
    }
  }
  
  // Private methods

  /// Initializes local audio/video via getUserMedia.
  /// Note: On iOS you may see console warnings from Apple's AVFoundation
  /// (FigCaptureSourceRemote, FigClock, err=-17281). These are internal framework
  /// logs; capture usually works. Ignore them unless the call actually fails.
  Future<void> _initializeMedia(bool isVideo) async {
    AppLogger.info('Initializing media: audio=true, video=$isVideo');
    
    final mediaConstraints = <String, dynamic>{
      'audio': {
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
      },
      'video': isVideo
          ? {
              'facingMode': 'user',
              'width': {'ideal': 1280},
              'height': {'ideal': 720},
              'frameRate': {'ideal': 30},
            }
          : false,
    };
    
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      _localStreamController.add(_localStream!);
      AppLogger.info('Local media stream initialized');
    } catch (e) {
      AppLogger.error('Failed to get user media', e);
      rethrow;
    }
  }
  
  Future<List<Map<String, dynamic>>> _fetchIceServers() async {
    const fallbackStun = [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];

    if (_authToken == null || _authToken!.isEmpty) {
      AppLogger.debug(
        'ICE: no auth token, using public STUN (stun.l.google.com). '
        'Configure /api/v1/ice-servers and ensure token sync for TURN.',
      );
      return fallbackStun;
    }

    AppLogger.info('Fetching ICE servers from ${AppConstants.iceServersUrl}');

    try {
      final response = await http.get(
        Uri.parse(AppConstants.iceServersUrl),
        headers: {
          'Authorization': 'Bearer $_authToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final raw = data['ice_servers'];
        if (raw is List && raw.isNotEmpty) {
          final iceServers = raw.cast<Map<String, dynamic>>();
          final urls = iceServers.map((s) {
            final u = s['urls'];
            if (u is String) return u;
            if (u is List) return u.join(', ');
            return '$u';
          }).toList();
          AppLogger.info('ICE servers: ${iceServers.length} from API — urls: $urls');
          return iceServers;
        }
      }
      final reason = response.statusCode > 0
          ? 'HTTP ${response.statusCode}'
          : 'invalid response';
      AppLogger.debug('ICE: API unavailable ($reason), using public STUN');
      return fallbackStun;
    } catch (e) {
      AppLogger.debug('ICE: fetch failed ($e), using public STUN');
      return fallbackStun;
    }
  }
  
  Future<void> _createPeerConnection() async {
    AppLogger.info('Creating peer connection...');
    _reconnectAttempts = 0;
    
    final iceServers = await _fetchIceServers();
    
    final configuration = <String, dynamic>{
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
      'iceTransportPolicy': 'all',
    };
    
    _peerConnection = await createPeerConnection(configuration);
    AppLogger.info('Peer connection created');
    
    // Add local stream tracks
    _localStream?.getTracks().forEach((track) {
      _peerConnection?.addTrack(track, _localStream!);
      AppLogger.debug('Added track: ${track.kind}');
    });
    
    // Handle remote stream (unified plan: merge all tracks into one stream)
    // Use createLocalMediaStream + addTrack; remote streams from onTrack don't support addTrack on native.
    _peerConnection?.onTrack = (RTCTrackEvent event) async {
      AppLogger.info('Remote track received: ${event.track.kind}');
      try {
        if (_remoteStream == null) {
          _remoteStream = await createLocalMediaStream('remote');
          await _remoteStream!.addTrack(event.track);
          _remoteStreamController.add(_remoteStream!);
        } else {
          await _remoteStream!.addTrack(event.track);
          _remoteStreamController.add(_remoteStream!);
        }
      } catch (e) {
        AppLogger.warning('Failed to add remote track: $e');
      }
    };
    
    // Handle ICE candidates
    _peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      if (_state.peerId != null && candidate.candidate != null) {
        _signaling.sendIceCandidate(_state.peerId!, {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };
    
    // Handle ICE connection state
    _peerConnection?.onIceConnectionState = (RTCIceConnectionState iceState) {
      AppLogger.info('ICE connection state: $iceState');
      _handleIceConnectionState(iceState);
    };
    
    // Handle peer connection state
    _peerConnection?.onConnectionState = (RTCPeerConnectionState peerState) {
      AppLogger.info('Peer connection state: $peerState');
      _handlePeerConnectionState(peerState);
    };
  }
  
  void _handleIceConnectionState(RTCIceConnectionState iceState) {
    switch (iceState) {
      case RTCIceConnectionState.RTCIceConnectionStateChecking:
        _setState(_state.copyWith(iceQuality: IceConnectionQuality.checking));
        break;
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
        _setState(_state.copyWith(
          iceQuality: IceConnectionQuality.connected,
          isEncrypted: true,
        ));
        _reconnectAttempts = 0;
        break;
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        _setState(_state.copyWith(
          iceQuality: IceConnectionQuality.completed,
          isEncrypted: true,
        ));
        break;
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
        _setState(_state.copyWith(iceQuality: IceConnectionQuality.disconnected));
        _attemptIceRestart();
        break;
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
        _setState(_state.copyWith(
          iceQuality: IceConnectionQuality.failed,
          isEncrypted: false,
        ));
        _handleIceFailure();
        break;
      case RTCIceConnectionState.RTCIceConnectionStateClosed:
        if (_state.status == CallStatus.failed) return; // already failed from timeout, skip
        _setState(_state.copyWith(
          iceQuality: IceConnectionQuality.unknown,
          isEncrypted: false,
        ));
        break;
      default:
        break;
    }
  }
  
  void _handlePeerConnectionState(RTCPeerConnectionState peerState) {
    switch (peerState) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        _setState(_state.copyWith(status: CallStatus.connecting));
        _startConnectingTimeout();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _cancelConnectingTimeout();
        _setState(_state.copyWith(status: CallStatus.connected));
        _startDurationTimer();
        AppLogger.info('Call connected - media is encrypted with DTLS-SRTP');
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        AppLogger.warning('Peer connection disconnected');
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _cancelConnectingTimeout();
        AppLogger.error('Peer connection failed');
        _setState(_state.copyWith(
          status: CallStatus.failed,
          errorMessage: 'Соединение потеряно',
        ));
        _cleanup();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        _cancelConnectingTimeout();
        if (_state.status == CallStatus.failed) return; // already failed from timeout, avoid double cleanup/pop
        _setState(CallState.idle.copyWith(status: CallStatus.ended));
        _cleanup();
        break;
      default:
        break;
    }
  }

  void _startConnectingTimeout() {
    _connectingTimeoutTimer?.cancel();
    _connectingTimeoutTimer = Timer(_connectingTimeoutDuration, () {
      if (_state.status != CallStatus.connecting) return;
      AppLogger.warning('Connecting timeout: ICE did not reach Connected in ${_connectingTimeoutDuration.inSeconds}s');
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Не удалось установить соединение. Проверьте интернет и TURN‑сервер.',
      ));
      _cleanup();
    });
  }

  void _cancelConnectingTimeout() {
    _connectingTimeoutTimer?.cancel();
    _connectingTimeoutTimer = null;
  }
  
  Future<void> _attemptIceRestart() async {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      AppLogger.error('Max ICE restart attempts reached');
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Не удалось восстановить соединение',
      ));
      _cleanup();
      return;
    }
    
    _reconnectAttempts++;
    AppLogger.info('Attempting ICE restart (attempt $_reconnectAttempts/$_maxReconnectAttempts)');
    
    try {
      final offer = await _peerConnection?.createOffer({'iceRestart': true});
      if (offer != null) {
        await _peerConnection?.setLocalDescription(offer);
        if (_state.peerId != null) {
          _signaling.sendOffer(_state.peerId!, offer.sdp!);
        }
      }
    } catch (e) {
      AppLogger.error('ICE restart failed', e);
    }
  }
  
  void _handleIceFailure() {
    if (_reconnectAttempts < _maxReconnectAttempts) {
      _attemptIceRestart();
    } else {
      _setState(_state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Не удалось установить соединение',
      ));
      _cleanup();
    }
  }
  
  Future<void> _createOffer() async {
    final offer = await _peerConnection?.createOffer();
    await _peerConnection?.setLocalDescription(offer!);
    
    if (_state.peerId != null) {
      _signaling.sendOffer(_state.peerId!, offer!.sdp!);
    }
  }
  
  Future<void> _createAnswer() async {
    final answer = await _peerConnection?.createAnswer();
    await _peerConnection?.setLocalDescription(answer!);
    
    if (_state.peerId != null) {
      _signaling.sendAnswer(_state.peerId!, answer!.sdp!);
    }
  }
  
  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _setState(_state.copyWith(
        callDuration: _state.callDuration + const Duration(seconds: 1),
      ));
    });
  }
  
  void _setState(CallState newState) {
    if (_state != newState) {
      _state = newState;
      _stateController.add(newState);
    }
  }
  
  Future<void> _cleanup() async {
    _durationTimer?.cancel();
    _durationTimer = null;
    _cancelConnectingTimeout();
    
    _pendingCandidates.clear();
    _remoteDescriptionSet = false;
    
    _localStream?.getTracks().forEach((track) => track.stop());
    _localStream?.dispose();
    _localStream = null;
    
    _remoteStream?.dispose();
    _remoteStream = null;
    
    await _peerConnection?.close();
    _peerConnection = null;
    
    _reconnectAttempts = 0;
  }
  
  /// Dispose all resources - should only be called when app is terminating
  void dispose() {
    _cleanup();
    _signalingSubscription?.cancel();
    _stateController.close();
    _localStreamController.close();
    _remoteStreamController.close();
    _instance = null;
  }
}
