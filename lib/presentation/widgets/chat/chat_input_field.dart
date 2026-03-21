import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/voice_record/voice_record_cubit.dart';

class ChatInputField extends StatelessWidget {
  final TextEditingController messageController;
  final VoidCallback onSendMessage;
  final String peerId;

  const ChatInputField({
    super.key,
    required this.messageController,
    required this.onSendMessage,
    required this.peerId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: Colors.grey[800]!,
              width: 0.5,
            ),
          ),
        ),
        child: SafeArea(
          child: Row(
            children: [
              BlocBuilder<VoiceRecordCubit, VoiceRecordState>(
                builder: (context, recordState) {
                  final isRecording = recordState is VoiceRecordRecording;
                  return GestureDetector(
                    onLongPressStart: (_) {
                      if (!isRecording) {
                        context.read<VoiceRecordCubit>().start();
                      }
                    },
                    onLongPressEnd: (_) {
                      if (isRecording) {
                        context.read<VoiceRecordCubit>().stop();
                      }
                    },
                    onTap: () {
                      if (isRecording) {
                        context.read<VoiceRecordCubit>().stop();
                      }
                    },
                    child: IconButton(
                      icon: Icon(
                        isRecording ? Icons.stop : Icons.mic,
                        color: isRecording ? Colors.red : null,
                      ),
                      onPressed: isRecording
                          ? () => context.read<VoiceRecordCubit>().stop()
                          : null,
                    ),
                  );
                },
              ),
              Expanded(
                child: TextField(
                  controller: messageController,
                  decoration: InputDecoration(
                    hintText: 'Message',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 5,
                  onSubmitted: (_) => onSendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white),
                  onPressed: onSendMessage,
                ),
              ),
            ],
          ),
        ),
    );
  }
}
