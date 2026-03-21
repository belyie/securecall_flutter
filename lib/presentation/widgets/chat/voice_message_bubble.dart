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
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? theme.colorScheme.primary : theme.colorScheme.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
        ),
        child: BlocBuilder<VoicePlaybackCubit, VoicePlaybackState>(
          buildWhen: (prev, next) {
            final playingId = next is VoicePlaybackPlaying || next is VoicePlaybackPaused
                ? (next as dynamic).messageId
                : null;
            return playingId == message.id || playingId == null;
          },
          builder: (context, playbackState) {
            final isThisPlaying = playbackState is VoicePlaybackPlaying &&
                playbackState.messageId == message.id;
            final isThisPaused = playbackState is VoicePlaybackPaused &&
                playbackState.messageId == message.id;
            final position = isThisPlaying
                ? playbackState.position
                : isThisPaused
                    ? playbackState.position
                    : Duration.zero;
            final duration = isThisPlaying
                ? playbackState.duration
                : isThisPaused
                    ? playbackState.duration
                    : Duration.zero;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        final cubit = context.read<VoicePlaybackCubit>();
                        if (message.mediaFileId == null) return;
                        if (isThisPlaying) {
                          cubit.pause();
                        } else if (isThisPaused) {
                          cubit.play(message.id, message.mediaFileId!);
                        } else {
                          cubit.play(message.id, message.mediaFileId!);
                        }
                      },
                      child: Icon(
                        isThisPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_filled,
                        size: 40,
                        color: isMe
                            ? Colors.white.withValues(alpha: 0.9)
                            : theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (duration > Duration.zero)
                          SizedBox(
                            width: 120,
                            child: LinearProgressIndicator(
                              value: duration.inMilliseconds > 0
                                  ? position.inMilliseconds /
                                      duration.inMilliseconds
                                  : 0,
                              backgroundColor: isMe
                                  ? Colors.white.withValues(alpha: 0.3)
                                  : Colors.grey[400],
                              valueColor: AlwaysStoppedAnimation(
                                isMe ? Colors.white : theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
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
                const SizedBox(height: 8),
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
            );
          },
        ),
      ),
    );
  }
}
