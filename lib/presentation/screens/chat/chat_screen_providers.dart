import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../core/network/signaling_client.dart';
import '../../../data/datasources/remote/message_remote_datasource.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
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
              signaling: di.sl<SignalingClient>(),
              messageDataSource: di.sl<MessageRemoteDataSource>(),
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
            );
            // Load messages when bloc is created
            chatBloc.add(ChatMessagesLoadRequested(peerId: conversation.peerId!));
            return chatBloc;
          },
        ),
        BlocProvider<CallBloc>(
          create: (_) => di.sl<CallBloc>(),
        ),
      ],
      child: ChatScreen(
        peerId: conversation.peerId!,
        peerName: conversation.peerName!,
        username: conversation.peerUsername ?? '',
      ),
    );
  }
}
