import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/chat/chat_message.dart';
import '../../blocs/voice_playback/voice_playback_cubit.dart';

class VoiceMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String Function(DateTime) onFormatTime;

  const VoiceMessageBubble({
    super.key,
    required this.message,
    required this.onFormatTime,
  });

  static const _bubbleWidth = 256.0;
  static const _progressBarWidth = 180.0;

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMe = message.isMe;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: BlocBuilder<VoicePlaybackCubit, VoicePlaybackState>(
        buildWhen: (prev, next) {
          final msgId = next is VoicePlaybackPlaying || next is VoicePlaybackPaused || next is VoicePlaybackLoading
              ? (next as dynamic).messageId as String
              : null;
          return msgId == message.id || msgId == null;
        },
        builder: (context, playbackState) {
          final isThisLoading = playbackState is VoicePlaybackLoading &&
              playbackState.messageId == message.id;
          final isThisPlaying = playbackState is VoicePlaybackPlaying &&
              playbackState.messageId == message.id;
          final isThisPaused = playbackState is VoicePlaybackPaused &&
              playbackState.messageId == message.id;
          final duration = switch (playbackState) {
            VoicePlaybackPlaying s when s.messageId == message.id => s.duration,
            VoicePlaybackPaused s when s.messageId == message.id => s.duration,
            _ => Duration.zero,
          };
          final position = switch (playbackState) {
            VoicePlaybackPlaying s when s.messageId == message.id => s.position,
            VoicePlaybackPaused s when s.messageId == message.id => s.position,
            _ => Duration.zero,
          };
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            width: _bubbleWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isMe ? theme.colorScheme.primary : theme.colorScheme.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isMe ? 16 : 4),
                bottomRight: Radius.circular(isMe ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: isThisLoading
                          ? null
                          : () {
                              final cubit = context.read<VoicePlaybackCubit>();
                              if (message.mediaFileId == null) return;
                              if (isThisPlaying) {
                                cubit.pause();
                              } else if (isThisPaused) {
                                cubit.play(message.id, message.mediaFileId!, isFromMe: isMe);
                              } else {
                                cubit.play(message.id, message.mediaFileId!, isFromMe: isMe);
                              }
                            },
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: isThisLoading
                            ? Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: isMe
                                        ? Colors.white.withValues(alpha: 0.9)
                                        : theme.colorScheme.primary,
                                  ),
                                ),
                              )
                            : Icon(
                                isThisPlaying
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_filled,
                                size: 40,
                                color: isMe
                                    ? Colors.white.withValues(alpha: 0.9)
                                    : theme.colorScheme.primary,
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SeekableProgressBar(
                          width: _progressBarWidth,
                          position: position,
                          duration: duration,
                          isMe: isMe,
                          theme: theme,
                          onSeek: (isThisPlaying || isThisPaused)
                              ? (seekPosition) {
                                  context
                                      .read<VoicePlaybackCubit>()
                                      .seek(seekPosition);
                                }
                              : null,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          duration > Duration.zero
                              ? '${_formatDuration(position)} / ${_formatDuration(duration)}'
                              : '0:00',
                          style: TextStyle(
                            fontSize: 12,
                            color: isMe
                                ? Colors.white.withValues(alpha: 0.8)
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      onFormatTime(message.timestamp),
                      style: TextStyle(
                        color: isMe
                            ? Colors.white.withValues(alpha: 0.7)
                            : Colors.grey[500],
                        fontSize: 10,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      Icon(
                        message.isRead
                            ? Icons.done_all
                            : message.isDelivered
                                ? Icons.done_all
                                : Icons.done,
                        size: 14,
                        color: message.isRead
                            ? Colors.blue[300]
                            : Colors.white.withValues(alpha: 0.7),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SeekableProgressBar extends StatelessWidget {
  final double width;
  final Duration position;
  final Duration duration;
  final bool isMe;
  final ThemeData theme;
  final void Function(Duration)? onSeek;

  const _SeekableProgressBar({
    required this.width,
    required this.position,
    required this.duration,
    required this.isMe,
    required this.theme,
    this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    final progress =
        duration.inMilliseconds > 0
            ? position.inMilliseconds / duration.inMilliseconds
            : 0.0;
    final backgroundColor =
        isMe ? Colors.white.withValues(alpha: 0.3) : Colors.grey[400]!;
    final valueColor =
        isMe ? Colors.white : theme.colorScheme.primary;

    return GestureDetector(
      onTapDown: onSeek != null
          ? (details) => _handleSeek(details.localPosition.dx)
          : null,
      onPanStart: onSeek != null
          ? (details) => _handleSeek(details.localPosition.dx)
          : null,
      onPanUpdate: onSeek != null
          ? (details) => _handleSeek(details.localPosition.dx)
          : null,
      child: SizedBox(
        width: width,
        height: 24,
        child: Center(
          child: Stack(
            alignment: Alignment.centerLeft,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: width,
                height: 4,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(
                width: width * progress.clamp(0.0, 1.0),
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: valueColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSeek(double localDx) {
    final fraction = (localDx / width).clamp(0.0, 1.0);
    final seekMs = (fraction * duration.inMilliseconds).round();
    onSeek?.call(Duration(milliseconds: seekMs));
  }
}
