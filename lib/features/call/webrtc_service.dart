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
  
  String? _currentPeerId;
  bool _isInitiator = false;
  
  Stream<MediaStream> get localStream => _localStreamController.stream;
  Stream<MediaStream> get remoteStream => _remoteStreamController.stream;
  Stream<CallState> get callState => _callStateController.stream;
  
  CallState _state = CallState.idle;
  CallState get state => _state;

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
    _isInitiator = false;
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
    _currentPeerId = peerId;
    _isInitiator = true;
    
    await _initializeMedia(isVideo);
    await _createPeerConnection();
    
    _signaling.sendCallRequest(peerId, isVideo ? 'video' : 'audio');
    _setState(CallState.ringing);
  }

  /// Accept an incoming call
  Future<void> acceptCall(bool isVideo) async {
    if (_currentPeerId == null) return;
    
    await _initializeMedia(isVideo);
    await _createPeerConnection();
    
    _signaling.sendCallAccept(_currentPeerId!);
    _setState(CallState.connecting);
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
    final mediaConstraints = <String, dynamic>{
      'audio': true,
      'video': isVideo
          ? {
              'facingMode': 'user',
              'width': {'ideal': 1280},
              'height': {'ideal': 720},
            }
          : false,
    };

    _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    _localStreamController.add(_localStream!);
  }

  /// Fetch ICE servers (including TURN credentials) from server
  Future<List<Map<String, dynamic>>> _fetchIceServers() async {
    try {
      final response = await http.get(
        Uri.parse(AppConstants.iceServersUrl),
        headers: {
          'Authorization': 'Bearer $_authToken',
          'Content-Type': 'application/json',
        },
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final servers = data['ice_servers'] as List<dynamic>;
        return servers.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      AppLogger.error('Failed to fetch ICE servers', e);
    }
    
    // Fallback to public STUN servers only
    return [
      {'urls': AppConstants.stunServer},
      {'urls': 'stun:stun.l.google.com:19302'},
    ];
  }

  Future<void> _createPeerConnection() async {
    // Fetch ICE servers with TURN credentials from server
    final iceServers = await _fetchIceServers();
    
    final configuration = <String, dynamic>{
      'iceServers': iceServers,
    };

    _peerConnection = await createPeerConnection(configuration);

    // Add local stream tracks
    _localStream?.getTracks().forEach((track) {
      _peerConnection?.addTrack(track, _localStream!);
    });

    // Handle remote stream
    _peerConnection?.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        _remoteStreamController.add(_remoteStream!);
      }
    };

    // Handle ICE candidates
    _peerConnection?.onIceCandidate = (RTCIceCandidate candidate) {
      if (_currentPeerId != null) {
        _signaling.sendIceCandidate(_currentPeerId!, {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };

    // Handle connection state changes
    _peerConnection?.onConnectionState = (RTCPeerConnectionState state) {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          _setState(CallState.connected);
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          _setState(CallState.ended);
          _cleanup();
          break;
        default:
          break;
      }
    };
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
    _isInitiator = false;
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
  }
}
