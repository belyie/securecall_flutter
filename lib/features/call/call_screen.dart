import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:securecall_flutter/features/call/webrtc_service.dart';

class CallScreen extends StatefulWidget {
  final WebRTCService webrtcService;
  final String peerName;
  final bool isVideo;
  final bool isIncoming;

  const CallScreen({
    super.key,
    required this.webrtcService,
    required this.peerName,
    required this.isVideo,
    required this.isIncoming,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = true;
  Duration _callDuration = Duration.zero;
  Timer? _durationTimer;
  
  StreamSubscription<CallState>? _callStateSubscription;
  StreamSubscription<MediaStream>? _localStreamSubscription;
  StreamSubscription<MediaStream>? _remoteStreamSubscription;

  @override
  void initState() {
    super.initState();
    _initRenderers();
    _subscribeToStreams();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  void _subscribeToStreams() {
    _callStateSubscription = widget.webrtcService.callState.listen((state) {
      if (state == CallState.connected) {
        _startDurationTimer();
      } else if (state == CallState.ended) {
        Navigator.of(context).pop();
      }
      setState(() {});
    });

    _localStreamSubscription = widget.webrtcService.localStream.listen((stream) {
      setState(() {
        _localRenderer.srcObject = stream;
      });
    });

    _remoteStreamSubscription = widget.webrtcService.remoteStream.listen((stream) {
      setState(() {
        _remoteRenderer.srcObject = stream;
      });
    });
  }

  void _startDurationTimer() {
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _callDuration += const Duration(seconds: 1);
      });
    });
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    
    if (duration.inHours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _callStateSubscription?.cancel();
    _localStreamSubscription?.cancel();
    _remoteStreamSubscription?.cancel();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.webrtcService.state;
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Remote video (full screen)
          if (widget.isVideo && state == CallState.connected)
            RTCVideoView(
              _remoteRenderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          else
            _buildAudioCallBackground(),

          // Local video (picture-in-picture)
          if (widget.isVideo && state == CallState.connected)
            Positioned(
              top: 60,
              right: 16,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 120,
                  height: 160,
                  child: RTCVideoView(
                    _localRenderer,
                    mirror: true,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
              ),
            ),

          // Call info overlay
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 20),
                // Peer name
                Text(
                  widget.peerName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                // Call status
                Text(
                  _getStatusText(state),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                // Controls
                if (state == CallState.ringing && widget.isIncoming)
                  _buildIncomingCallControls()
                else if (state == CallState.connected || state == CallState.connecting)
                  _buildActiveCallControls()
                else if (state == CallState.ringing && !widget.isIncoming)
                  _buildOutgoingCallControls(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioCallBackground() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.8),
            Colors.black,
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 60,
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(
                widget.peerName[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getStatusText(CallState state) {
    switch (state) {
      case CallState.ringing:
        return widget.isIncoming ? 'Incoming call...' : 'Calling...';
      case CallState.connecting:
        return 'Connecting...';
      case CallState.connected:
        return _formatDuration(_callDuration);
      case CallState.ended:
        return 'Call ended';
      default:
        return '';
    }
  }

  Widget _buildIncomingCallControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildControlButton(
          icon: Icons.call_end,
          color: Colors.red,
          onPressed: () {
            widget.webrtcService.rejectCall();
          },
          label: 'Decline',
        ),
        _buildControlButton(
          icon: Icons.call,
          color: Colors.green,
          onPressed: () {
            widget.webrtcService.acceptCall(widget.isVideo);
          },
          label: 'Accept',
        ),
      ],
    );
  }

  Widget _buildOutgoingCallControls() {
    return _buildControlButton(
      icon: Icons.call_end,
      color: Colors.red,
      onPressed: () {
        widget.webrtcService.endCall();
      },
      label: 'Cancel',
    );
  }

  Widget _buildActiveCallControls() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildControlButton(
              icon: _isMuted ? Icons.mic_off : Icons.mic,
              color: _isMuted ? Colors.red : Colors.white.withOpacity(0.3),
              onPressed: () {
                widget.webrtcService.toggleMute();
                setState(() {
                  _isMuted = !_isMuted;
                });
              },
              label: _isMuted ? 'Unmute' : 'Mute',
            ),
            if (widget.isVideo)
              _buildControlButton(
                icon: _isCameraOff ? Icons.videocam_off : Icons.videocam,
                color: _isCameraOff ? Colors.red : Colors.white.withOpacity(0.3),
                onPressed: () {
                  widget.webrtcService.toggleCamera();
                  setState(() {
                    _isCameraOff = !_isCameraOff;
                  });
                },
                label: _isCameraOff ? 'Camera On' : 'Camera Off',
              ),
            _buildControlButton(
              icon: _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: Colors.white.withOpacity(0.3),
              onPressed: () {
                setState(() {
                  _isSpeakerOn = !_isSpeakerOn;
                });
                // TODO: Toggle speaker
              },
              label: _isSpeakerOn ? 'Speaker' : 'Earpiece',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.isVideo)
              Padding(
                padding: const EdgeInsets.only(right: 20),
                child: _buildControlButton(
                  icon: Icons.flip_camera_ios,
                  color: Colors.white.withOpacity(0.3),
                  onPressed: () {
                    widget.webrtcService.switchCamera();
                  },
                  label: 'Flip',
                  small: true,
                ),
              ),
            _buildControlButton(
              icon: Icons.call_end,
              color: Colors.red,
              onPressed: () {
                widget.webrtcService.endCall();
              },
              label: 'End',
              large: true,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    required String label,
    bool large = false,
    bool small = false,
  }) {
    final size = large ? 70.0 : (small ? 50.0 : 60.0);
    final iconSize = large ? 32.0 : (small ? 20.0 : 24.0);

    return Column(
      children: [
        GestureDetector(
          onTap: onPressed,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: iconSize,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
