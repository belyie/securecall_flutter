import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/logger.dart';
import '../../../domain/repositories/media_repository.dart';

abstract class VoicePlaybackState {
  const VoicePlaybackState();
}

class VoicePlaybackIdle extends VoicePlaybackState {
  const VoicePlaybackIdle();
}

class VoicePlaybackLoading extends VoicePlaybackState {
  final String messageId;

  const VoicePlaybackLoading(this.messageId);
}

class VoicePlaybackPlaying extends VoicePlaybackState {
  final String messageId;
  final Duration position;
  final Duration duration;

  const VoicePlaybackPlaying(this.messageId, this.position, this.duration);
}

class VoicePlaybackPaused extends VoicePlaybackState {
  final String messageId;
  final Duration position;
  final Duration duration;

  const VoicePlaybackPaused(this.messageId, this.position, this.duration);
}

class VoicePlaybackError extends VoicePlaybackState {
  final String message;

  const VoicePlaybackError(this.message);
}

class VoicePlaybackCubit extends Cubit<VoicePlaybackState> {
  final MediaRepository _mediaRepository;
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;

  VoicePlaybackCubit(this._mediaRepository) : super(const VoicePlaybackIdle()) {
    _stateSub = _player.onPlayerStateChanged.listen(_onPlayerStateChanged);
  }

  void _onPlayerStateChanged(PlayerState state) {
    if (state == PlayerState.stopped || state == PlayerState.completed) {
      _positionSub?.cancel();
      _durationSub?.cancel();
      if (this.state is! VoicePlaybackIdle) {
        emit(const VoicePlaybackIdle());
      }
    }
  }

  String? _playingMessageId;
  Duration _currentPosition = Duration.zero;
  Duration _currentDuration = Duration.zero;

  Future<void> play(String messageId, String mediaFileId) async {
    if (state is VoicePlaybackPlaying && (state as VoicePlaybackPlaying).messageId == messageId) {
      await _player.resume();
      return;
    }
    if (state is VoicePlaybackPaused && (state as VoicePlaybackPaused).messageId == messageId) {
      await _player.resume();
      return;
    }
    await _player.stop();
    _playingMessageId = messageId;
    emit(VoicePlaybackLoading(messageId));
    final result = await _mediaRepository.downloadToCache(mediaFileId);
    result.fold(
      (failure) {
        _playingMessageId = null;
        emit(VoicePlaybackError(failure.message));
        AppLogger.warning('Voice playback download failed: ${failure.message}');
      },
      (localPath) async {
        try {
          _positionSub?.cancel();
          _durationSub?.cancel();
          _currentPosition = Duration.zero;
          _currentDuration = Duration.zero;
          _positionSub = _player.onPositionChanged.listen((d) {
            if (_playingMessageId == messageId) {
              _currentPosition = d;
              emit(VoicePlaybackPlaying(messageId, d, _currentDuration));
            }
          });
          _durationSub = _player.onDurationChanged.listen((d) {
            if (_playingMessageId == messageId) {
              _currentDuration = d;
              emit(VoicePlaybackPlaying(messageId, _currentPosition, d));
            }
          });
          await _player.play(DeviceFileSource(localPath));
          emit(VoicePlaybackPlaying(messageId, Duration.zero, _currentDuration));
        } catch (e) {
          _playingMessageId = null;
          AppLogger.error('Voice playback failed', e);
          emit(VoicePlaybackError(e.toString()));
        }
      },
    );
  }

  Future<void> pause() async {
    if (state is VoicePlaybackPlaying) {
      await _player.pause();
      final s = state as VoicePlaybackPlaying;
      emit(VoicePlaybackPaused(s.messageId, s.position, s.duration));
    }
  }

  Future<void> stop() async {
    await _player.stop();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  String? get playingMessageId {
    final s = state;
    if (s is VoicePlaybackPlaying) return s.messageId;
    if (s is VoicePlaybackPaused) return s.messageId;
    return null;
  }

  @override
  Future<void> close() async {
    await _stateSub?.cancel();
    await _positionSub?.cancel();
    await _durationSub?.cancel();
    _player.dispose();
    return super.close();
  }
}
