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
        if (mounted) {
          Navigator.of(context).pop();
        }
      }
      if (mounted) {
        setState(() {});
      }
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
            _AudioCallBackground(peerName: widget.peerName),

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
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                // Controls
                if (state == CallState.ringing && widget.isIncoming)
                  _IncomingCallControls(
                    webrtcService: widget.webrtcService,
                    isVideo: widget.isVideo,
                  )
                else if (state == CallState.connected || state == CallState.connecting)
                  _ActiveCallControls(
                    webrtcService: widget.webrtcService,
                    isVideo: widget.isVideo,
                    isMuted: _isMuted,
                    isCameraOff: _isCameraOff,
                    isSpeakerOn: _isSpeakerOn,
                    onMuteToggle: () {
                      widget.webrtcService.toggleMute();
                      setState(() {
                        _isMuted = !_isMuted;
                      });
                    },
                    onCameraToggle: () {
                      widget.webrtcService.toggleCamera();
                      setState(() {
                        _isCameraOff = !_isCameraOff;
                      });
                    },
                    onSpeakerToggle: () {
                      setState(() {
                        _isSpeakerOn = !_isSpeakerOn;
                      });
                    },
                  )
                else if (state == CallState.ringing && !widget.isIncoming)
                  _OutgoingCallControls(webrtcService: widget.webrtcService),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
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
}

class _AudioCallBackground extends StatelessWidget {
  final String peerName;

  const _AudioCallBackground({required this.peerName});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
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
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              child: Text(
                peerName[0].toUpperCase(),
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
}

class _IncomingCallControls extends StatelessWidget {
  final WebRTCService webrtcService;
  final bool isVideo;

  const _IncomingCallControls({
    required this.webrtcService,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _ControlButton(
          icon: Icons.call_end,
          color: Colors.red,
          onPressed: () {
            webrtcService.rejectCall();
          },
          label: 'Decline',
        ),
        _ControlButton(
          icon: Icons.call,
          color: Colors.green,
          onPressed: () {
            webrtcService.acceptCall(isVideo);
          },
          label: 'Accept',
        ),
      ],
    );
  }
}

class _OutgoingCallControls extends StatelessWidget {
  final WebRTCService webrtcService;

  const _OutgoingCallControls({required this.webrtcService});

  @override
  Widget build(BuildContext context) {
    return _ControlButton(
      icon: Icons.call_end,
      color: Colors.red,
      onPressed: () {
        webrtcService.endCall();
      },
      label: 'Cancel',
    );
  }
}

class _ActiveCallControls extends StatelessWidget {
  final WebRTCService webrtcService;
  final bool isVideo;
  final bool isMuted;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final VoidCallback onMuteToggle;
  final VoidCallback onCameraToggle;
  final VoidCallback onSpeakerToggle;

  const _ActiveCallControls({
    required this.webrtcService,
    required this.isVideo,
    required this.isMuted,
    required this.isCameraOff,
    required this.isSpeakerOn,
    required this.onMuteToggle,
    required this.onCameraToggle,
    required this.onSpeakerToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ControlButton(
              icon: isMuted ? Icons.mic_off : Icons.mic,
              color: isMuted ? Colors.red : Colors.white.withValues(alpha: 0.3),
              onPressed: onMuteToggle,
              label: isMuted ? 'Unmute' : 'Mute',
            ),
            if (isVideo)
              _ControlButton(
                icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
                color: isCameraOff ? Colors.red : Colors.white.withValues(alpha: 0.3),
                onPressed: onCameraToggle,
                label: isCameraOff ? 'Camera On' : 'Camera Off',
              ),
            _ControlButton(
              icon: isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: Colors.white.withValues(alpha: 0.3),
              onPressed: onSpeakerToggle,
              label: isSpeakerOn ? 'Speaker' : 'Earpiece',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isVideo)
              Padding(
                padding: const EdgeInsets.only(right: 20),
                child: _ControlButton(
                  icon: Icons.flip_camera_ios,
                  color: Colors.white.withValues(alpha: 0.3),
                  onPressed: () {
                    webrtcService.switchCamera();
                  },
                  label: 'Flip',
                  small: true,
                ),
              ),
            _ControlButton(
              icon: Icons.call_end,
              color: Colors.red,
              onPressed: () {
                webrtcService.endCall();
              },
              label: 'End',
              large: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  final String label;
  final bool large;
  final bool small;

  const _ControlButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    required this.label,
    this.large = false,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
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
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
