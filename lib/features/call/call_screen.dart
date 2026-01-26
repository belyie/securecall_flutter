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
  bool _isEncrypted = false;
  IceConnectionQuality _iceQuality = IceConnectionQuality.unknown;
  Duration _callDuration = Duration.zero;
  Timer? _durationTimer;
  
  StreamSubscription<CallState>? _callStateSubscription;
  StreamSubscription<MediaStream>? _localStreamSubscription;
  StreamSubscription<MediaStream>? _remoteStreamSubscription;
  StreamSubscription<bool>? _encryptionSubscription;
  StreamSubscription<IceConnectionQuality>? _iceQualitySubscription;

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
      } else if (state == CallState.ended || state == CallState.failed) {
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

    _encryptionSubscription = widget.webrtcService.encryptionStatus.listen((encrypted) {
      if (mounted) {
        setState(() {
          _isEncrypted = encrypted;
        });
      }
    });

    _iceQualitySubscription = widget.webrtcService.iceQuality.listen((quality) {
      if (mounted) {
        setState(() {
          _iceQuality = quality;
        });
      }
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
    _encryptionSubscription?.cancel();
    _iceQualitySubscription?.cancel();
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
                // Encryption indicator
                _EncryptionIndicator(
                  isEncrypted: _isEncrypted,
                  iceQuality: _iceQuality,
                  state: state,
                ),
                const SizedBox(height: 12),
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
        return widget.isIncoming ? 'Входящий звонок...' : 'Вызов...';
      case CallState.connecting:
        return 'Подключение...';
      case CallState.connected:
        return _formatDuration(_callDuration);
      case CallState.ended:
        return 'Звонок завершён';
      case CallState.failed:
        return 'Ошибка соединения';
      case CallState.idle:
        return '';
    }
  }
}

/// Encryption status indicator widget
class _EncryptionIndicator extends StatelessWidget {
  final bool isEncrypted;
  final IceConnectionQuality iceQuality;
  final CallState state;

  const _EncryptionIndicator({
    required this.isEncrypted,
    required this.iceQuality,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    // Don't show during ringing/idle states
    if (state == CallState.ringing || state == CallState.idle) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _getBackgroundColor(),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getIcon(),
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            _getStatusText(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Color _getBackgroundColor() {
    if (state == CallState.failed) {
      return Colors.red.withValues(alpha: 0.8);
    }
    if (isEncrypted) {
      return Colors.green.withValues(alpha: 0.8);
    }
    if (state == CallState.connecting) {
      return Colors.orange.withValues(alpha: 0.8);
    }
    return Colors.grey.withValues(alpha: 0.8);
  }

  IconData _getIcon() {
    if (state == CallState.failed) {
      return Icons.error_outline;
    }
    if (isEncrypted) {
      return Icons.lock;
    }
    if (state == CallState.connecting) {
      return Icons.sync;
    }
    return Icons.lock_open;
  }

  String _getStatusText() {
    if (state == CallState.failed) {
      return 'Соединение не удалось';
    }
    if (isEncrypted) {
      return 'Зашифровано (DTLS-SRTP)';
    }
    if (state == CallState.connecting) {
      return 'Установка защищённого соединения...';
    }
    return 'Ожидание шифрования';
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
          label: 'Отклонить',
        ),
        _ControlButton(
          icon: Icons.call,
          color: Colors.green,
          onPressed: () {
            webrtcService.acceptCall(isVideo);
          },
          label: 'Ответить',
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
      label: 'Отмена',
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
              label: isMuted ? 'Вкл. микр.' : 'Выкл. микр.',
            ),
            if (isVideo)
              _ControlButton(
                icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
                color: isCameraOff ? Colors.red : Colors.white.withValues(alpha: 0.3),
                onPressed: onCameraToggle,
                label: isCameraOff ? 'Вкл. камеру' : 'Выкл. камеру',
              ),
            _ControlButton(
              icon: isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: Colors.white.withValues(alpha: 0.3),
              onPressed: onSpeakerToggle,
              label: isSpeakerOn ? 'Динамик' : 'Наушник',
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
                  label: 'Камера',
                  small: true,
                ),
              ),
            _ControlButton(
              icon: Icons.call_end,
              color: Colors.red,
              onPressed: () {
                webrtcService.endCall();
              },
              label: 'Завершить',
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
