import 'package:permission_handler/permission_handler.dart';
import '../utils/logger.dart';

/// Result of permission request
class PermissionResult {
  final bool granted;
  final bool permanentlyDenied;
  final String? deniedPermission;

  const PermissionResult({
    required this.granted,
    this.permanentlyDenied = false,
    this.deniedPermission,
  });

  factory PermissionResult.granted() => const PermissionResult(granted: true);

  factory PermissionResult.denied(String permission) => PermissionResult(
        granted: false,
        deniedPermission: permission,
      );

  factory PermissionResult.permanentlyDenied(String permission) =>
      PermissionResult(
        granted: false,
        permanentlyDenied: true,
        deniedPermission: permission,
      );
}

/// Service for handling app permissions
class PermissionService {
  /// Request microphone permission for audio calls
  Future<PermissionResult> requestMicrophonePermission() async {
    AppLogger.info('Requesting microphone permission');
    
    final status = await Permission.microphone.status;
    AppLogger.debug('Current microphone status: $status');
    
    if (status.isGranted) {
      AppLogger.info('Microphone permission already granted');
      return PermissionResult.granted();
    }
    
    if (status.isPermanentlyDenied) {
      AppLogger.warning('Microphone permission permanently denied');
      return PermissionResult.permanentlyDenied('microphone');
    }
    
    final result = await Permission.microphone.request();
    AppLogger.info('Microphone permission result: $result');
    
    if (result.isGranted) {
      return PermissionResult.granted();
    } else if (result.isPermanentlyDenied) {
      return PermissionResult.permanentlyDenied('microphone');
    } else {
      return PermissionResult.denied('microphone');
    }
  }

  /// Request camera permission for video calls
  Future<PermissionResult> requestCameraPermission() async {
    AppLogger.info('Requesting camera permission');
    
    final status = await Permission.camera.status;
    AppLogger.debug('Current camera status: $status');
    
    if (status.isGranted) {
      AppLogger.info('Camera permission already granted');
      return PermissionResult.granted();
    }
    
    if (status.isPermanentlyDenied) {
      AppLogger.warning('Camera permission permanently denied');
      return PermissionResult.permanentlyDenied('camera');
    }
    
    final result = await Permission.camera.request();
    AppLogger.info('Camera permission result: $result');
    
    if (result.isGranted) {
      return PermissionResult.granted();
    } else if (result.isPermanentlyDenied) {
      return PermissionResult.permanentlyDenied('camera');
    } else {
      return PermissionResult.denied('camera');
    }
  }

  /// Request permissions for audio call (microphone only)
  Future<PermissionResult> requestAudioCallPermissions() async {
    AppLogger.info('Requesting permissions for audio call');
    return await requestMicrophonePermission();
  }

  /// Request permissions for video call (microphone + camera)
  Future<PermissionResult> requestVideoCallPermissions() async {
    AppLogger.info('Requesting permissions for video call');
    
    // Request microphone first
    final micResult = await requestMicrophonePermission();
    if (!micResult.granted) {
      return micResult;
    }
    
    // Then request camera
    final cameraResult = await requestCameraPermission();
    return cameraResult;
  }

  /// Request call permissions based on call type
  Future<PermissionResult> requestCallPermissions({required bool isVideo}) async {
    if (isVideo) {
      return await requestVideoCallPermissions();
    } else {
      return await requestAudioCallPermissions();
    }
  }

  /// Check if microphone permission is granted
  Future<bool> isMicrophoneGranted() async {
    return await Permission.microphone.isGranted;
  }

  /// Check if camera permission is granted
  Future<bool> isCameraGranted() async {
    return await Permission.camera.isGranted;
  }

  /// Check if all permissions for call are granted
  Future<bool> areCallPermissionsGranted({required bool isVideo}) async {
    final micGranted = await isMicrophoneGranted();
    if (!micGranted) return false;
    
    if (isVideo) {
      final cameraGranted = await isCameraGranted();
      return cameraGranted;
    }
    
    return true;
  }

  /// Open app settings (when permissions are permanently denied)
  Future<bool> openSettings() async {
    AppLogger.info('Opening app settings');
    return await openAppSettings();
  }
}
