import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class VoiceRecordService {
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  Future<bool> start() async {
    if (_isRecording) return false;
    try {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(), path: path);
      _isRecording = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> stop() async {
    if (!_isRecording) return null;
    try {
      final path = await _recorder.stop();
      _isRecording = false;
      return path != null && File(path).existsSync() ? path : null;
    } catch (_) {
      _isRecording = false;
      return null;
    }
  }

  Future<void> cancel() async {
    if (!_isRecording) return;
    await _recorder.cancel();
    _isRecording = false;
  }

  void dispose() {
    _recorder.dispose();
  }
}
