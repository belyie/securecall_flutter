import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';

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
  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<PlayerState>? _stateSub;

  VoicePlaybackCubit(this._mediaRepository) : super(const VoicePlaybackIdle()) {
    _stateSub = _player.playerStateStream.listen(_onPlayerStateChanged);
  }

  void _onPlayerStateChanged(PlayerState playerState) {
    if (playerState.processingState == ProcessingState.completed ||
        playerState.processingState == ProcessingState.idle) {
      _eventSub?.cancel();
      if (this.state is! VoicePlaybackIdle) {
        emit(const VoicePlaybackIdle());
      }
    }
  }

  String? _playingMessageId;
  Duration _currentPosition = Duration.zero;
  Duration _currentDuration = Duration.zero;

  Future<void> play(String messageId, String mediaFileId) async {
    if (state is VoicePlaybackPlaying &&
        (state as VoicePlaybackPlaying).messageId == messageId) {
      await _player.play();
      return;
    }
    if (state is VoicePlaybackPaused &&
        (state as VoicePlaybackPaused).messageId == messageId) {
      await _player.play();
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
          final file = File(localPath);
          if (!await file.exists()) {
            _playingMessageId = null;
            emit(const VoicePlaybackError('Audio file not found'));
            return;
          }
          if (await file.length() == 0) {
            _playingMessageId = null;
            emit(const VoicePlaybackError('Audio file is empty'));
            return;
          }
          _eventSub?.cancel();
          _currentPosition = Duration.zero;
          _currentDuration = Duration.zero;
          _eventSub = _player.playbackEventStream.listen((event) {
            if (_playingMessageId == messageId) {
              _currentPosition = event.updatePosition;
              _currentDuration = event.duration ?? Duration.zero;
              if ((event.processingState == ProcessingState.ready ||
                      event.processingState == ProcessingState.buffering) &&
                  _player.playing) {
                emit(VoicePlaybackPlaying(
                    messageId, _currentPosition, _currentDuration));
              }
            }
          });
          await _player.setAudioSource(
            AudioSource.uri(Uri.file(localPath)),
            initialPosition: Duration.zero,
            preload: true,
          );
          await _player.play();
          final duration = _player.duration ?? Duration.zero;
          emit(VoicePlaybackPlaying(messageId, Duration.zero, duration));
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
    await _eventSub?.cancel();
    await _stateSub?.cancel();
    await _player.dispose();
    return super.close();
  }
}
