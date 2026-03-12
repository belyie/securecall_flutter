import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../features/call/call_screen.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/call/call_state.dart';
import '../../blocs/call_ui/call_ui_bloc.dart';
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
    
    // Handle requesting permissions - do NOT navigate, just wait
    if (state.status == CallStateStatus.requestingPermissions) {
      // Do nothing - wait for permissions to be granted or denied
      // This prevents navigation before permissions are checked
      return;
    }
    
    // Handle permission denied - show dialog (don't navigate to call screen)
    if (state.status == CallStateStatus.permissionDenied) {
      // Close call screen if it's already open
      if (_isNavigatingToCall) {
        _isNavigatingToCall = false;
        Navigator.of(context).popUntil((route) {
          if (route.isFirst) return true;
          final routeName = route.settings.name;
          return routeName == null || !routeName.contains('CallScreen');
        });
      }
      
      if (!_isShowingPermissionDialog) {
        _isShowingPermissionDialog = true;
        _showPermissionDeniedDialog(context, state, callBloc);
      }
      return;
    }
    
    if (state.status == CallStateStatus.ringing && state.isIncoming) {
      // Incoming call - show dialog
      if (!_isShowingIncomingDialog) {
        _isShowingIncomingDialog = true;
        _showIncomingCallDialog(context, state, callBloc);
      }
    } else if (state.status == CallStateStatus.ringing && !state.isIncoming) {
      // Outgoing call - navigate to call screen only after permissions are granted
      // (ringing status is set AFTER permissions are granted in CallManager)
      if (!_isNavigatingToCall && state.peerId != null && state.peerName != null) {
        _isNavigatingToCall = true;
        _navigateToCallScreen(context, state);
      }
    } else if (state.status == CallStateStatus.connecting ||
        state.status == CallStateStatus.connected) {
      // For incoming calls that were accepted - navigate after dialog was closed
      // DO NOT navigate for outgoing calls on connecting status - wait for ringing
      // Only navigate if not already navigating (to avoid duplicate navigation)
      if (!_isNavigatingToCall && 
          state.peerId != null && 
          state.peerName != null &&
          state.isIncoming) { // Only for incoming calls
        _isNavigatingToCall = true;
        _navigateToCallScreen(context, state);
      }
    } else if (state.status == CallStateStatus.error) {
      // Close call screen if open and show error
      if (_isNavigatingToCall) {
        _isNavigatingToCall = false;
        Navigator.of(context).popUntil((route) {
          if (route.isFirst) return true;
          final routeName = route.settings.name;
          return routeName == null || !routeName.contains('CallScreen');
        });
      }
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
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Необходимы разрешения'),
        content: Text(
          state.errorMessage ?? 'Для звонка необходимы разрешения на использование микрофона и камеры',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _isShowingPermissionDialog = false;
              callBloc.add(const CallResetRequested());
            },
            child: const Text('Отмена'),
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
            )
          else
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _isShowingPermissionDialog = false;
                // Retry permission request
                callBloc.add(const CallPermissionsRetryRequested());
              },
              child: const Text('Запросить разрешения'),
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
        callerUsername: state.peerUsername,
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
        builder: (_) => BlocProvider(
          create: (_) => CallUiBloc(),
          child: CallScreen(
            peerName: state.peerName!,
            peerUsername: state.peerUsername,
            isVideo: state.isVideo,
            isIncoming: state.isIncoming,
          ),
        ),
      ),
    );
  }
}
