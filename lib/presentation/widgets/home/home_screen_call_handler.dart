import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../features/call/call_screen.dart';
import '../../../features/call/webrtc_service.dart' as webrtc;
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/call/call_state.dart' as bloc;
import 'incoming_call_dialog.dart';

/// Handles call state changes and navigation
/// Separated for better code organization and testability
class HomeScreenCallHandler {
  static void handleCallState(BuildContext context, bloc.CallState state) {
    // Cache bloc instance for reuse
    final callBloc = context.read<CallBloc>();
    
    if (state.status == bloc.CallStateStatus.ringing && state.isIncoming) {
      _showIncomingCallDialog(context, state, callBloc);
    } else if (state.status == bloc.CallStateStatus.connecting ||
        state.status == bloc.CallStateStatus.connected) {
      if (state.peerId != null && state.peerName != null) {
        _navigateToCallScreen(
          context,
          callBloc: callBloc,
          peerId: state.peerId!,
          peerName: state.peerName!,
          isVideo: state.isVideo,
          isIncoming: state.isIncoming,
        );
      }
    }
  }

  static void _showIncomingCallDialog(
    BuildContext context,
    bloc.CallState state,
    CallBloc callBloc,
  ) {
    if (state.peerId == null || state.peerName == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => IncomingCallDialog(
        callerId: state.peerId!,
        callerName: state.peerName!,
        isVideo: state.isVideo,
        onAccept: () {
          Navigator.of(dialogContext).pop();
          callBloc.add(CallAcceptRequested(isVideo: state.isVideo));
        },
        onReject: () {
          Navigator.of(dialogContext).pop();
          callBloc.add(const CallRejectRequested());
        },
      ),
    );
  }

  static void _navigateToCallScreen(
    BuildContext context, {
    required CallBloc callBloc,
    required String peerId,
    required String peerName,
    required bool isVideo,
    required bool isIncoming,
  }) {
    final webrtcService = di.sl<webrtc.WebRTCService>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: callBloc,
          child: CallScreen(
            webrtcService: webrtcService,
            peerName: peerName,
            isVideo: isVideo,
            isIncoming: isIncoming,
          ),
        ),
      ),
    );
  }
}
