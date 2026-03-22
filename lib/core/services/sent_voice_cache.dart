import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Caches plain (unencrypted) copies of voice messages we sent.
/// Needed because we encrypt for recipient only - we can't decrypt our own sent media.
class SentVoiceCache {
  static const _dirName = 'sent_voice';
  static const _fileNamePrefix = 'voice_sent_';

  Future<String> _getCacheDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDir.path}/$_dirName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  /// Save a sent voice file to cache (call after successful upload).
  Future<void> save(String mediaFileId, String sourceFilePath) async {
    try {
      final dir = await _getCacheDir();
      final file = File(sourceFilePath);
      if (!await file.exists()) return;
      final dest = File('$dir/$_fileNamePrefix$mediaFileId.m4a');
      await file.copy(dest.path);
    } catch (_) {
      // Ignore - cache miss is acceptable
    }
  }

  /// Get cached path for our sent voice, or null if not found.
  Future<String?> getPath(String mediaFileId) async {
    try {
      final dir = await _getCacheDir();
      final file = File('$dir/$_fileNamePrefix$mediaFileId.m4a');
      if (await file.exists()) {
        return file.path;
      }
    } catch (_) {}
    return null;
  }
}
