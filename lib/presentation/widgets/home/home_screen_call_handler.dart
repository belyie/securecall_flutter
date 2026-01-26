import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../features/call/call_screen.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/call/call_state.dart';
import 'incoming_call_dialog.dart';

/// Handles call state changes and navigation
/// Separated for better code organization and testability
class HomeScreenCallHandler {
  // Track if we already navigated to call screen to prevent duplicates
  static bool _isNavigatingToCall = false;
  static bool _isShowingIncomingDialog = false;
  static bool _isShowingPermissionDialog = false;

  static void handleCallState(BuildContext context, CallState state) {
    final callBloc = context.read<CallBloc>();
    
    // Reset navigation flags when call ends or goes idle
    if (state.status == CallStateStatus.idle ||
        state.status == CallStateStatus.ended) {
      _isNavigatingToCall = false;
      _isShowingIncomingDialog = false;
      _isShowingPermissionDialog = false;
      return;
    }
    
    if (state.status == CallStateStatus.ringing && state.isIncoming) {
      // Incoming call - show dialog
      if (!_isShowingIncomingDialog) {
        _isShowingIncomingDialog = true;
        _showIncomingCallDialog(context, state, callBloc);
      }
    } else if (state.status == CallStateStatus.ringing && !state.isIncoming) {
      // Outgoing call - navigate to call screen immediately
      if (!_isNavigatingToCall && state.peerId != null && state.peerName != null) {
        _isNavigatingToCall = true;
        _navigateToCallScreen(context, state);
      }
    } else if (state.status == CallStateStatus.connecting ||
        state.status == CallStateStatus.connected) {
      // For incoming calls that were accepted - navigate after dialog was closed
      if (!_isNavigatingToCall && state.peerId != null && state.peerName != null) {
        _isNavigatingToCall = true;
        _navigateToCallScreen(context, state);
      }
    } else if (state.status == CallStateStatus.permissionDenied) {
      if (!_isShowingPermissionDialog) {
        _isShowingPermissionDialog = true;
        _showPermissionDeniedDialog(context, state, callBloc);
      }
    } else if (state.status == CallStateStatus.error) {
      _showErrorSnackBar(context, state.errorMessage ?? 'Ошибка звонка');
    }
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static void _showPermissionDeniedDialog(
    BuildContext context,
    CallState state,
    CallBloc callBloc,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Разрешения не предоставлены'),
        content: Text(state.errorMessage ?? 'Для звонка необходимы разрешения'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _isShowingPermissionDialog = false;
              callBloc.add(const CallResetRequested());
            },
            child: const Text('Закрыть'),
          ),
          if (state.permissionPermanentlyDenied)
            TextButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                _isShowingPermissionDialog = false;
                await callBloc.openAppSettings();
                callBloc.add(const CallResetRequested());
              },
              child: const Text('Открыть настройки'),
            ),
        ],
      ),
    );
  }

  static void _showIncomingCallDialog(
    BuildContext context,
    CallState state,
    CallBloc callBloc,
  ) {
    if (state.peerId == null || state.peerName == null) {
      _isShowingIncomingDialog = false;
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => IncomingCallDialog(
        callerId: state.peerId!,
        callerName: state.peerName!,
        isVideo: state.isVideo,
        onAccept: () {
          Navigator.of(dialogContext).pop();
          _isShowingIncomingDialog = false;
          callBloc.add(CallAcceptRequested(isVideo: state.isVideo));
        },
        onReject: () {
          Navigator.of(dialogContext).pop();
          _isShowingIncomingDialog = false;
          callBloc.add(const CallRejectRequested());
        },
      ),
    );
  }

  static void _navigateToCallScreen(BuildContext context, CallState state) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CallScreen(
          peerName: state.peerName!,
          isVideo: state.isVideo,
          isIncoming: state.isIncoming,
        ),
      ),
    );
  }
}
