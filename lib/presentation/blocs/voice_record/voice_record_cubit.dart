import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/services/permission_service.dart';
import '../../../core/services/voice_record_service.dart';

abstract class VoiceRecordState {
  const VoiceRecordState();
}

class VoiceRecordIdle extends VoiceRecordState {
  const VoiceRecordIdle();
}

class VoiceRecordRecording extends VoiceRecordState {
  final int durationSeconds;

  const VoiceRecordRecording(this.durationSeconds);
}

class VoiceRecordStopped extends VoiceRecordState {
  final String filePath;

  const VoiceRecordStopped(this.filePath);
}

class VoiceRecordError extends VoiceRecordState {
  final String message;

  const VoiceRecordError(this.message);
}

abstract class VoiceRecordEvent {
  const VoiceRecordEvent();
}

class VoiceRecordStartRequested extends VoiceRecordEvent {
  const VoiceRecordStartRequested();
}

class VoiceRecordStopRequested extends VoiceRecordEvent {
  const VoiceRecordStopRequested();
}

class VoiceRecordReset extends VoiceRecordEvent {
  const VoiceRecordReset();
}

class VoiceRecordCubit extends Cubit<VoiceRecordState> {
  final VoiceRecordService _recordService;
  final PermissionService _permissionService;
  Timer? _durationTimer;

  VoiceRecordCubit({
    required VoiceRecordService recordService,
    required PermissionService permissionService,
  })  : _recordService = recordService,
        _permissionService = permissionService,
        super(const VoiceRecordIdle());

  Future<void> start() async {
    if (state is VoiceRecordRecording) return;
    if (state is VoiceRecordStopped) return;
    final permResult = await _permissionService.requestMicrophonePermission();
    if (!permResult.granted) {
      emit(VoiceRecordError(
        permResult.permanentlyDenied ? 'Microphone permission denied' : 'Microphone access required',
      ));
      return;
    }
    final started = await _recordService.start();
    if (!started) {
      emit(const VoiceRecordError('Failed to start recording'));
      return;
    }
    emit(const VoiceRecordRecording(0));
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state is VoiceRecordRecording) {
        final s = state as VoiceRecordRecording;
        emit(VoiceRecordRecording(s.durationSeconds + 1));
      }
    });
  }

  Future<void> stop() async {
    _durationTimer?.cancel();
    _durationTimer = null;
    if (state is! VoiceRecordRecording) return;
    final path = await _recordService.stop();
    if (path != null && path.isNotEmpty) {
      emit(VoiceRecordStopped(path));
    } else {
      emit(const VoiceRecordError('Recording failed'));
    }
  }

  void reset() {
    _durationTimer?.cancel();
    _durationTimer = null;
    emit(const VoiceRecordIdle());
  }

  void clearError() {
    if (state is VoiceRecordError) {
      emit(const VoiceRecordIdle());
    }
  }

  @override
  Future<void> close() {
    _durationTimer?.cancel();
    _recordService.dispose();
    return super.close();
  }
}
