import 'dart:async';
import 'dart:convert';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:securecall_flutter/core/constants/app_constants.dart';
import 'package:securecall_flutter/core/network/signaling_client.dart';
import 'package:securecall_flutter/core/utils/logger.dart';

enum CallState {
  idle,
  ringing,
  connecting,
  connected,
  ended,
  failed,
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

class WebRTCService {
  final SignalingClient _signaling;
  String? _authToken;
  
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  
  final _localStreamController = StreamController<MediaStream>.broadcast();
  final _remoteStreamController = StreamController<MediaStream>.broadcast();
  final _callStateController = StreamController<CallState>.broadcast();
  final _iceQualityController = StreamController<IceConnectionQuality>.broadcast();
  final _encryptionStatusController = StreamController<bool>.broadcast();
  
  String? _currentPeerId;
  bool _isEncrypted = false;
  IceConnectionQuality _iceQuality = IceConnectionQuality.unknown;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 3;
  
  Stream<MediaStream> get localStream => _localStreamController.stream;
  Stream<MediaStream> get remoteStream => _remoteStreamController.stream;
  Stream<CallState> get callState => _callStateController.stream;
  Stream<IceConnectionQuality> get iceQuality => _iceQualityController.stream;
  Stream<bool> get encryptionStatus => _encryptionStatusController.stream;
  
  CallState _state = CallState.idle;
  CallState get state => _state;
  bool get isEncrypted => _isEncrypted;
  IceConnectionQuality get currentIceQuality => _iceQuality;

  WebRTCService(this._signaling) {
    _signaling.messages.listen(_handleSignalingMessage);
  }
  
  /// Set auth token for fetching ICE servers
  void setAuthToken(String token) {
    _authToken = token;
  }

  void _handleSignalingMessage(SignalingMessage message) async {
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
  }

  Future<void> _handleIncomingCall(SignalingMessage message) async {
    _currentPeerId = message.from;
    _setState(CallState.ringing);
    // UI should show incoming call dialog
  }

  Future<void> _handleCallAccepted(SignalingMessage message) async {
    _setState(CallState.connecting);
    await _createOffer();
  }

  void _handleCallRejected(SignalingMessage message) {
    _setState(CallState.ended);
    _cleanup();
  }

  Future<void> _handleCallEnded(SignalingMessage message) async {
    _setState(CallState.ended);
    await _cleanup();
  }

  Future<void> _handleOffer(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    final sdp = payload['sdp'] as String;
    
    await _peerConnection?.setRemoteDescription(
      RTCSessionDescription(sdp, 'offer'),
    );
    
    await _createAnswer();
  }

  Future<void> _handleAnswer(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    final sdp = payload['sdp'] as String;
    
    await _peerConnection?.setRemoteDescription(
      RTCSessionDescription(sdp, 'answer'),
    );
  }

  Future<void> _handleCandidate(SignalingMessage message) async {
    final payload = message.payload as Map<String, dynamic>;
    
    final candidate = RTCIceCandidate(
      payload['candidate'] as String,
      payload['sdpMid'] as String?,
      payload['sdpMLineIndex'] as int?,
    );
    
    await _peerConnection?.addCandidate(candidate);
  }

  /// Start an outgoing call
  Future<void> startCall(String peerId, bool isVideo) async {
    AppLogger.info('Starting ${isVideo ? 'video' : 'audio'} call to $peerId');
    _currentPeerId = peerId;
    _setEncrypted(false);
    
    try {
      await _initializeMedia(isVideo);
      await _createPeerConnection();
      
      _signaling.sendCallRequest(peerId, isVideo ? 'video' : 'audio');
      _setState(CallState.ringing);
    } catch (e) {
      AppLogger.error('Failed to start call', e);
      _setState(CallState.failed);
      _cleanup();
    }
  }

  /// Accept an incoming call
  Future<void> acceptCall(bool isVideo) async {
    if (_currentPeerId == null) return;
    
    AppLogger.info('Accepting ${isVideo ? 'video' : 'audio'} call from $_currentPeerId');
    _setEncrypted(false);
    
    try {
      await _initializeMedia(isVideo);
      await _createPeerConnection();
      
      _signaling.sendCallAccept(_currentPeerId!);
      _setState(CallState.connecting);
    } catch (e) {
      AppLogger.error('Failed to accept call', e);
      _setState(CallState.failed);
      _cleanup();
    }
  }

  /// Reject an incoming call
  void rejectCall() {
    if (_currentPeerId != null) {
      _signaling.sendCallReject(_currentPeerId!);
    }
    _setState(CallState.ended);
    _cleanup();
  }

  /// End the current call
  Future<void> endCall() async {
    if (_currentPeerId != null) {
      _signaling.sendCallEnd(_currentPeerId!);
    }
    _setState(CallState.ended);
    await _cleanup();
  }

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

  /// Fetch ICE servers (including TURN credentials) from server
  Future<List<Map<String, dynamic>>> _fetchIceServers() async {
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
        final data = jsonDecode(response.body);
        final servers = data['ice_servers'] as List<dynamic>;
        final iceServers = servers.cast<Map<String, dynamic>>();
        AppLogger.info('ICE servers fetched successfully: ${iceServers.length} servers');
        for (final server in iceServers) {
          AppLogger.debug('ICE server: ${server['urls']}');
        }
        return iceServers;
      } else {
        AppLogger.warning('ICE servers request failed with status: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Failed to fetch ICE servers', e);
    }
    
    // Fallback to public STUN servers only
    AppLogger.warning('Using fallback STUN servers (no TURN - may fail behind strict NAT)');
    return [
      {'urls': AppConstants.stunServer},
      {'urls': 'stun:stun.l.google.com:19302'},
    ];
  }

  Future<void> _createPeerConnection() async {
    AppLogger.info('Creating peer connection...');
    _reconnectAttempts = 0;
    
    // Fetch ICE servers with TURN credentials from server
    final iceServers = await _fetchIceServers();
    
    final configuration = <String, dynamic>{
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
      'iceTransportPolicy': 'all', // Use both STUN and TURN
    };

    _peerConnection = await createPeerConnection(configuration);
    AppLogger.info('Peer connection created');

    // Add local stream tracks
    _localStream?.getTracks().forEach((track) {
      _peerConnection?.addTrack(track, _localStream!);
      AppLogger.debug('Added track: ${track.kind}');
    });

    // Handle remote stream
    _peerConnection?.onTrack = (RTCTrackEvent event) {
      AppLogger.info('Remote track received: ${event.track.kind}');
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        _remoteStreamController.add(_remoteStream!);
      }
    };

    // Handle ICE candidates
    _peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      if (_currentPeerId != null && candidate.candidate != null) {
        AppLogger.debug('ICE candidate: ${_parseIceCandidateType(candidate.candidate!)}');
        _signaling.sendIceCandidate(_currentPeerId!, {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };

    // Handle ICE gathering state
    _peerConnection?.onIceGatheringState = (RTCIceGatheringState state) {
      AppLogger.info('ICE gathering state: $state');
    };

    // Handle ICE connection state (more detailed than connection state)
    _peerConnection?.onIceConnectionState = (RTCIceConnectionState state) {
      AppLogger.info('ICE connection state: $state');
      _handleIceConnectionState(state);
    };

    // Handle connection state changes
    _peerConnection?.onConnectionState = (RTCPeerConnectionState state) {
      AppLogger.info('Peer connection state: $state');
      _handlePeerConnectionState(state);
    };

    // Handle signaling state
    _peerConnection?.onSignalingState = (RTCSignalingState state) {
      AppLogger.debug('Signaling state: $state');
    };
  }

  /// Parse ICE candidate type for logging
  String _parseIceCandidateType(String candidate) {
    if (candidate.contains('typ host')) return 'host';
    if (candidate.contains('typ srflx')) return 'srflx (STUN)';
    if (candidate.contains('typ relay')) return 'relay (TURN)';
    if (candidate.contains('typ prflx')) return 'prflx (peer reflexive)';
    return 'unknown';
  }

  /// Handle ICE connection state changes
  void _handleIceConnectionState(RTCIceConnectionState state) {
    switch (state) {
      case RTCIceConnectionState.RTCIceConnectionStateChecking:
        _setIceQuality(IceConnectionQuality.checking);
        break;
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
        _setIceQuality(IceConnectionQuality.connected);
        _setEncrypted(true); // DTLS-SRTP is active when ICE connects
        _reconnectAttempts = 0;
        break;
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        _setIceQuality(IceConnectionQuality.completed);
        _setEncrypted(true);
        break;
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
        _setIceQuality(IceConnectionQuality.disconnected);
        AppLogger.warning('ICE disconnected - attempting to recover...');
        _attemptIceRestart();
        break;
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
        _setIceQuality(IceConnectionQuality.failed);
        _setEncrypted(false);
        AppLogger.error('ICE connection failed');
        _handleIceFailure();
        break;
      case RTCIceConnectionState.RTCIceConnectionStateClosed:
        _setIceQuality(IceConnectionQuality.unknown);
        _setEncrypted(false);
        break;
      default:
        break;
    }
  }

  /// Handle peer connection state changes
  void _handlePeerConnectionState(RTCPeerConnectionState state) {
    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        _setState(CallState.connecting);
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _setState(CallState.connected);
        AppLogger.info('Call connected - media is encrypted with DTLS-SRTP');
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        AppLogger.warning('Peer connection disconnected');
        // Don't end call immediately - ICE might recover
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        AppLogger.error('Peer connection failed');
        _setState(CallState.failed);
        _cleanup();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        _setState(CallState.ended);
        _cleanup();
        break;
      default:
        break;
    }
  }

  /// Attempt ICE restart on disconnection
  Future<void> _attemptIceRestart() async {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      AppLogger.error('Max ICE restart attempts reached');
      _setState(CallState.failed);
      _cleanup();
      return;
    }

    _reconnectAttempts++;
    AppLogger.info('Attempting ICE restart (attempt $_reconnectAttempts/$_maxReconnectAttempts)');

    try {
      // Create new offer with ICE restart flag
      final offer = await _peerConnection?.createOffer({
        'iceRestart': true,
      });
      
      if (offer != null) {
        await _peerConnection?.setLocalDescription(offer);
        if (_currentPeerId != null) {
          _signaling.sendOffer(_currentPeerId!, offer.sdp!);
        }
      }
    } catch (e) {
      AppLogger.error('ICE restart failed', e);
    }
  }

  /// Handle ICE failure
  void _handleIceFailure() {
    if (_reconnectAttempts < _maxReconnectAttempts) {
      _attemptIceRestart();
    } else {
      _setState(CallState.failed);
      _cleanup();
    }
  }

  void _setIceQuality(IceConnectionQuality quality) {
    _iceQuality = quality;
    _iceQualityController.add(quality);
  }

  void _setEncrypted(bool encrypted) {
    _isEncrypted = encrypted;
    _encryptionStatusController.add(encrypted);
  }

  Future<void> _createOffer() async {
    final offer = await _peerConnection?.createOffer();
    await _peerConnection?.setLocalDescription(offer!);
    
    if (_currentPeerId != null) {
      _signaling.sendOffer(_currentPeerId!, offer!.sdp!);
    }
  }

  Future<void> _createAnswer() async {
    final answer = await _peerConnection?.createAnswer();
    await _peerConnection?.setLocalDescription(answer!);
    
    if (_currentPeerId != null) {
      _signaling.sendAnswer(_currentPeerId!, answer!.sdp!);
    }
  }

  void _setState(CallState state) {
    _state = state;
    _callStateController.add(state);
  }

  Future<void> _cleanup() async {
    _localStream?.getTracks().forEach((track) => track.stop());
    _localStream?.dispose();
    _localStream = null;

    _remoteStream?.dispose();
    _remoteStream = null;

    await _peerConnection?.close();
    _peerConnection = null;

    _currentPeerId = null;
  }

  // Media controls
  void toggleMute() {
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = !track.enabled;
    });
  }

  void toggleCamera() {
    _localStream?.getVideoTracks().forEach((track) {
      track.enabled = !track.enabled;
    });
  }

  Future<void> switchCamera() async {
    final videoTrack = _localStream?.getVideoTracks().firstOrNull;
    if (videoTrack != null) {
      await Helper.switchCamera(videoTrack);
    }
  }

  void dispose() {
    _cleanup();
    _localStreamController.close();
    _remoteStreamController.close();
    _callStateController.close();
    _iceQualityController.close();
    _encryptionStatusController.close();
  }
}
