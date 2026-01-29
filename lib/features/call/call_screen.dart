import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'call_manager.dart';

class CallScreen extends StatefulWidget {
  final String peerName;
  final String? peerUsername;
  final bool isVideo;
  final bool isIncoming;

  const CallScreen({
    super.key,
    required this.peerName,
    this.peerUsername,
    required this.isVideo,
    required this.isIncoming,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  final CallManager _callManager = CallManager.instance;
  
  StreamSubscription<CallState>? _stateSubscription;
  StreamSubscription<MediaStream>? _localStreamSubscription;
  StreamSubscription<MediaStream>? _remoteStreamSubscription;
  
  bool _hasLocalStream = false;
  bool _hasRemoteStream = false;
  bool _renderersReady = false;
  bool _hasPopped = false;
  MediaStream? _pendingLocalStream;
  MediaStream? _pendingRemoteStream;

  @override
  void initState() {
    super.initState();
    _subscribeToStreams();
    _initRenderers();
    // Enable speaker by default for calls
    _callManager.setSpeaker(true);
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
    if (!mounted) return;
    _renderersReady = true;
    setState(() {});

    // Apply pending or current streams only after renderers are ready
    final local = _pendingLocalStream ?? _callManager.currentLocalStream;
    final remote = _pendingRemoteStream ?? _callManager.currentRemoteStream;
    _pendingLocalStream = null;
    _pendingRemoteStream = null;
    if (local != null) {
      _localRenderer.srcObject = local;
      if (mounted) setState(() => _hasLocalStream = true);
    }
    if (remote != null) {
      _remoteRenderer.srcObject = remote;
      if (mounted) setState(() => _hasRemoteStream = true);
    }
  }

  void _subscribeToStreams() {
    _stateSubscription = _callManager.stateStream.listen((state) {
      if (state.status == CallStatus.ended || state.status == CallStatus.failed) {
        if (!_hasPopped && mounted) {
          _hasPopped = true;
          Navigator.of(context).pop();
        }
      }
      if (mounted) setState(() {});
    });

    _localStreamSubscription = _callManager.localStream.listen((stream) {
      if (!mounted) return;
      if (!_renderersReady) {
        _pendingLocalStream = stream;
        return;
      }
      setState(() {
        _localRenderer.srcObject = stream;
        _hasLocalStream = true;
      });
    });

    _remoteStreamSubscription = _callManager.remoteStream.listen((stream) {
      if (!mounted) return;
      if (!_renderersReady) {
        _pendingRemoteStream = stream;
        return;
      }
      setState(() {
        _remoteRenderer.srcObject = stream;
        _hasRemoteStream = true;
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

  /// Handle back button press - show confirmation dialog
  Future<bool> _onWillPop() async {
    final state = _callManager.state;
    
    // If call is already ended or idle, allow navigation
    if (state.status == CallStatus.idle || 
        state.status == CallStatus.ended ||
        state.status == CallStatus.failed) {
      return true;
    }
    
    // Allow immediate exit if permissions are being requested
    // Note: permissionDenied should not reach this screen
    if (state.status == CallStatus.requestingPermissions) {
      await _callManager.endCall();
      return true;
    }
    
    // Show confirmation dialog
    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Завершить звонок?'),
        content: const Text('Вы уверены, что хотите завершить текущий звонок?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Завершить'),
          ),
        ],
      ),
    );
    
    if (shouldEnd == true) {
      await _callManager.endCall();
      return true;
    }
    
    return false;
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _localStreamSubscription?.cancel();
    _remoteStreamSubscription?.cancel();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _callManager.state;
    final isVideoCall = widget.isVideo || state.isVideo;
    final showRemoteVideo = isVideoCall && _hasRemoteStream && state.status == CallStatus.connected;
    final showLocalVideo = isVideoCall && _hasLocalStream && !state.isCameraOff;
    
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final shouldPop = await _onWillPop();
        if (!mounted) return;
        if (shouldPop) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Background - remote video or gradient
            if (showRemoteVideo)
              Positioned.fill(
                child: RTCVideoView(
                  _remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              )
            else
              Positioned.fill(
                child: _CallBackground(
                  peerName: widget.peerName,
                  isVideo: isVideoCall,
                ),
              ),

            // Local video (picture-in-picture) - show whenever we have local stream for video calls
            if (showLocalVideo)
              Positioned(
                top: MediaQuery.of(context).padding.top + 16,
                right: 16,
                child: GestureDetector(
                  onTap: () {
                    // Could add tap to switch cameras or expand
                  },
                  child: Container(
                    width: 100,
                    height: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: RTCVideoView(
                        _localRenderer,
                        mirror: true,
                        objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                      ),
                    ),
                  ),
                ),
              ),

            // Main content overlay - centered
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const Spacer(flex: 1),
                    
                    // Call info - centered vertically
                    _CallInfo(
                      peerName: widget.peerName,
                      peerUsername: widget.peerUsername,
                      statusText: _getStatusText(state),
                      state: state,
                    ),
                    
                    const Spacer(flex: 2),
                    
                    // Controls at bottom
                    _CallControls(
                      state: state,
                      callManager: _callManager,
                      isIncoming: widget.isIncoming,
                      isVideo: widget.isVideo,
                    ),
                    
                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getStatusText(CallState state) {
    switch (state.status) {
      case CallStatus.ringing:
        return widget.isIncoming ? 'Входящий звонок...' : 'Вызов...';
      case CallStatus.connecting:
      case CallStatus.requestingPermissions:
        return 'Подключение...';
      case CallStatus.connected:
        return _formatDuration(state.callDuration);
      case CallStatus.ended:
        return 'Звонок завершён';
      case CallStatus.failed:
        return state.errorMessage ?? 'Ошибка соединения';
      case CallStatus.permissionDenied:
        return 'Нет разрешений';
      case CallStatus.idle:
        return '';
    }
  }
}

/// Call controls widget - displays appropriate controls based on call state
class _CallControls extends StatelessWidget {
  final CallState state;
  final CallManager callManager;
  final bool isIncoming;
  final bool isVideo;

  const _CallControls({
    required this.state,
    required this.callManager,
    required this.isIncoming,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    // Show cancel button if permissions are being requested
    // Note: permissionDenied should not reach this screen
    if (state.status == CallStatus.requestingPermissions) {
      return _ControlButton(
        icon: Icons.call_end,
        color: Colors.red,
        onPressed: () => callManager.endCall(),
        label: 'Отмена',
        large: true,
      );
    }
    
    if (state.status == CallStatus.ringing && isIncoming) {
      return _IncomingCallControls(
        callManager: callManager,
        isVideo: isVideo,
      );
    } else if (state.status == CallStatus.connected || 
               state.status == CallStatus.connecting ||
               state.status == CallStatus.ringing) {
      return _ActiveCallControls(
        callManager: callManager,
        state: state,
        isOutgoingRinging: state.status == CallStatus.ringing && !isIncoming,
      );
    }
    return const SizedBox.shrink();
  }
}

/// Call info widget - displays peer name and status centered
class _CallInfo extends StatelessWidget {
  final String peerName;
  final String? peerUsername;
  final String statusText;
  final CallState state;

  const _CallInfo({
    required this.peerName,
    this.peerUsername,
    required this.statusText,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Avatar
        CircleAvatar(
          radius: 50,
          backgroundColor: Colors.white.withValues(alpha: 0.2),
          child: Text(
            peerName.isNotEmpty ? peerName[0].toUpperCase() : '?',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 20),
        
        // Peer name
        Text(
          peerName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        if (peerUsername != null && peerUsername!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '@$peerUsername',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 8),
        
        // Call status
        Text(
          statusText,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 16,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        
        // Encryption indicator
        _EncryptionIndicator(state: state),
      ],
    );
  }
}

/// Background for call screen
class _CallBackground extends StatelessWidget {
  final String peerName;
  final bool isVideo;

  const _CallBackground({
    required this.peerName,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.4),
            Colors.black87,
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
    );
  }
}

/// Encryption status indicator widget
class _EncryptionIndicator extends StatelessWidget {
  final CallState state;

  const _EncryptionIndicator({required this.state});

  @override
  Widget build(BuildContext context) {
    // Don't show during ringing/idle states
    if (state.status == CallStatus.ringing || state.status == CallStatus.idle) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _getBackgroundColor(),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getIcon(),
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 8),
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
    if (state.status == CallStatus.failed) {
      return Colors.red.withValues(alpha: 0.8);
    }
    if (state.isEncrypted) {
      return Colors.green.withValues(alpha: 0.8);
    }
    if (state.status == CallStatus.connecting) {
      return Colors.orange.withValues(alpha: 0.8);
    }
    return Colors.grey.withValues(alpha: 0.8);
  }

  IconData _getIcon() {
    if (state.status == CallStatus.failed) {
      return Icons.error_outline;
    }
    if (state.isEncrypted) {
      return Icons.lock;
    }
    if (state.status == CallStatus.connecting) {
      return Icons.sync;
    }
    return Icons.lock_open;
  }

  String _getStatusText() {
    if (state.status == CallStatus.failed) {
      return 'Ошибка соединения';
    }
    if (state.isEncrypted) {
      return 'Зашифровано';
    }
    if (state.status == CallStatus.connecting) {
      return 'Подключение...';
    }
    return 'Ожидание';
  }
}

class _IncomingCallControls extends StatelessWidget {
  final CallManager callManager;
  final bool isVideo;

  const _IncomingCallControls({
    required this.callManager,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ControlButton(
          icon: Icons.call_end,
          color: Colors.red,
          onPressed: () => callManager.rejectCall(),
          label: 'Отклонить',
          large: true,
        ),
        const SizedBox(width: 60),
        _ControlButton(
          icon: Icons.call,
          color: Colors.green,
          onPressed: () => callManager.acceptCall(isVideo: isVideo),
          label: 'Ответить',
          large: true,
        ),
      ],
    );
  }
}

class _ActiveCallControls extends StatelessWidget {
  final CallManager callManager;
  final CallState state;
  final bool isOutgoingRinging;

  const _ActiveCallControls({
    required this.callManager,
    required this.state,
    this.isOutgoingRinging = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top row of controls
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Mute button
            _ControlButton(
              icon: state.isMuted ? Icons.mic_off : Icons.mic,
              color: state.isMuted 
                  ? Colors.red 
                  : Colors.white.withValues(alpha: 0.2),
              onPressed: () => callManager.toggleMute(),
              label: state.isMuted ? 'Вкл. микр.' : 'Микрофон',
            ),
            const SizedBox(width: 24),
            
            // Speaker button
            _ControlButton(
              icon: state.isSpeakerOn ? Icons.volume_up : Icons.hearing,
              color: Colors.white.withValues(alpha: 0.2),
              onPressed: () => callManager.toggleSpeaker(),
              label: state.isSpeakerOn ? 'Динамик' : 'Наушник',
            ),
            
            // Camera button (only for video calls)
            if (state.isVideo) ...[
              const SizedBox(width: 24),
              _ControlButton(
                icon: state.isCameraOff ? Icons.videocam_off : Icons.videocam,
                color: state.isCameraOff 
                    ? Colors.red 
                    : Colors.white.withValues(alpha: 0.2),
                onPressed: () => callManager.toggleCamera(),
                label: state.isCameraOff ? 'Вкл. камеру' : 'Камера',
              ),
            ],
            
            // Switch camera button (only for video calls when camera is on)
            if (state.isVideo && !state.isCameraOff) ...[
              const SizedBox(width: 24),
              _ControlButton(
                icon: Icons.flip_camera_ios,
                color: Colors.white.withValues(alpha: 0.2),
                onPressed: () => callManager.switchCamera(),
                label: 'Развернуть',
                small: true,
              ),
            ],
          ],
        ),
        
        const SizedBox(height: 32),
        
        // End call button
        _ControlButton(
          icon: Icons.call_end,
          color: Colors.red,
          onPressed: () => callManager.endCall(),
          label: isOutgoingRinging ? 'Отмена' : 'Завершить',
          large: true,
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
    final size = large ? 64.0 : (small ? 48.0 : 56.0);
    final iconSize = large ? 28.0 : (small ? 20.0 : 24.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          elevation: 4,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                color: Colors.white,
                size: iconSize,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
