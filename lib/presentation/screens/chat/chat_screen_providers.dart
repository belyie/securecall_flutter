import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../core/network/signaling_client.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../../domain/repositories/media_repository.dart';
import '../../../domain/usecases/message/get_messages_usecase.dart';
import '../../../domain/usecases/message/mark_conversation_as_read_usecase.dart';
import '../../../domain/usecases/message/send_message_usecase.dart';
import '../../../domain/usecases/message/send_voice_message_usecase.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
import '../../blocs/voice_playback/voice_playback_cubit.dart';
import '../../blocs/voice_record/voice_record_cubit.dart';
import 'chat_screen.dart';

/// Widget that provides all necessary BLoCs for ChatScreen
class ChatScreenProviders extends StatelessWidget {
  final ConversationEntity conversation;
  final ChatListBloc chatListBloc;
  final String? currentUserId;

  const ChatScreenProviders({
    super.key,
    required this.conversation,
    required this.chatListBloc,
    this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ChatBloc>(
          create: (_) {
            final chatBloc = ChatBloc(
              getMessagesUseCase: di.sl<GetMessagesUseCase>(),
              sendMessageUseCase: di.sl<SendMessageUseCase>(),
              sendVoiceMessageUseCase: di.sl<SendVoiceMessageUseCase>(),
              markConversationAsReadUseCase: di.sl<MarkConversationAsReadUseCase>(),
              signaling: di.sl<SignalingClient>(),
              currentUserId: currentUserId,
              onMessageSent: (peerId, message, timestamp) {
                chatListBloc.add(
                  ChatListMessageSent(
                    peerId: peerId,
                    message: message,
                    timestamp: timestamp,
                  ),
                );
              },
              onConversationMarkedAsRead: (peerId) {
                chatListBloc.add(ChatListConversationRead(conversationId: peerId));
              },
            );
            // Load messages (mark as read is done inside bloc after load)
            chatBloc.add(ChatMessagesLoadRequested(peerId: conversation.peerId!));
            return chatBloc;
          },
        ),
        BlocProvider<CallBloc>(
          create: (_) => di.sl<CallBloc>(),
        ),
        BlocProvider<VoiceRecordCubit>(
          create: (_) => di.sl<VoiceRecordCubit>(),
        ),
        BlocProvider<VoicePlaybackCubit>(
          create: (_) => VoicePlaybackCubit(di.sl<MediaRepository>()),
        ),
      ],
      child: BlocListener<VoicePlaybackCubit, VoicePlaybackState>(
        listenWhen: (prev, next) => next is VoicePlaybackError,
        listener: (context, state) {
          if (state is VoicePlaybackError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            );
          }
        },
        child: ChatScreen(
          peerId: conversation.peerId!,
          peerName: conversation.peerName!,
          username: conversation.peerUsername ?? '',
        ),
      ),
    );
  }
}
