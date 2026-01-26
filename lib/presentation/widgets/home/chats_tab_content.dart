import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../core/localization/app_strings.dart';
import '../../../data/datasources/remote/message_remote_datasource.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
import '../../blocs/chat_list/chat_list_state.dart';
import '../common/empty_state.dart';
import '../common/user_avatar.dart';
import '../../../features/chat/chat_screen.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../../core/network/signaling_client.dart';

/// Chats tab content widget
class ChatsTabContent extends StatefulWidget {
  final VoidCallback? onNewChat;

  const ChatsTabContent({
    super.key,
    this.onNewChat,
  });

  @override
  State<ChatsTabContent> createState() => _ChatsTabContentState();
}

class _ChatsTabContentState extends State<ChatsTabContent> {
  bool _hasLoaded = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChatListBloc, ChatListState>(
      builder: (context, state) {
        // Auto-load on initial state (only once)
        if (state.status == ChatListStatus.initial && !_hasLoaded) {
          _hasLoaded = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            try {
              final bloc = context.read<ChatListBloc>();
              bloc.add(const ChatListLoadRequested());
            } catch (e) {
              // BLoC might be disposed, ignore
            }
          });
          return const Center(child: CircularProgressIndicator());
        }
        
        if (state.status == ChatListStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == ChatListStatus.error) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red[300],
                ),
                const SizedBox(height: 16),
                Text(
                  state.errorMessage ?? 'Ошибка загрузки',
                  style: TextStyle(color: Colors.red[300]),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    context.read<ChatListBloc>().add(const ChatListLoadRequested());
                  },
                  child: const Text('Повторить'),
                ),
              ],
            ),
          );
        }

        if (state.conversations.isEmpty) {
          return EmptyState(
            icon: Icons.chat_bubble_outline,
            title: AppStrings.noChatsTitle,
            subtitle: AppStrings.noChatsSubtitle,
            action: widget.onNewChat != null
                ? FilledButton.icon(
                    onPressed: widget.onNewChat,
                    icon: const Icon(Icons.add),
                    label: const Text(AppStrings.startChat),
                  )
                : null,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<ChatListBloc>().add(const ChatListRefreshRequested());
          },
          child: ListView.builder(
            itemCount: state.conversations.length,
            itemBuilder: (context, index) {
              final conversation = state.conversations[index];
              return _ChatListItem(
                conversation: conversation,
                onTap: () => _openChat(context, conversation),
              );
            },
          ),
        );
      },
    );
  }

  void _openChat(BuildContext context, ConversationEntity conversation) {
    if (conversation.peerId == null || conversation.peerName == null) {
      return;
    }

    // Get BLoC instances at the start
    final chatListBloc = context.read<ChatListBloc>();
    
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MultiBlocProvider(
          providers: [
            BlocProvider<ChatBloc>(
              create: (_) {
                // Get current user ID from AuthBloc if available
                String? currentUserId;
                try {
                  final authBloc = context.read<AuthBloc>();
                  currentUserId = authBloc.state.user?.id;
                } catch (_) {
                  // AuthBloc not in context
                }
                
                // Set up callback to update chat list when message is sent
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
            onVideoCall: () {
              context.read<CallBloc>().add(
                    CallStartRequested(
                      peerId: conversation.peerId!,
                      peerName: conversation.peerName!,
                      isVideo: true,
                    ),
                  );
            },
            onAudioCall: () {
              context.read<CallBloc>().add(
                    CallStartRequested(
                      peerId: conversation.peerId!,
                      peerName: conversation.peerName!,
                      isVideo: false,
                    ),
                  );
            },
          ),
        ),
      ),
    );
  }
}

/// Chat list item widget
class _ChatListItem extends StatelessWidget {
  final ConversationEntity conversation;
  final VoidCallback onTap;

  const _ChatListItem({
    required this.conversation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUnread = conversation.unreadCount > 0;

    return ListTile(
      leading: _ChatListItemAvatar(conversation: conversation),
      title: Text(
        conversation.displayName,
        style: TextStyle(
          fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: conversation.lastMessage != null
          ? Text(
              conversation.lastMessage!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hasUnread
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (conversation.lastMessageAt != null)
            Text(
              _formatTime(conversation.lastMessageAt!),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (hasUnread) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                conversation.unreadCount > 99 ? '99+' : '${conversation.unreadCount}',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0) {
      // Today - show time
      final hour = dateTime.hour.toString().padLeft(2, '0');
      final minute = dateTime.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } else if (difference.inDays == 1) {
      return 'Вчера';
    } else if (difference.inDays < 7) {
      // This week - show day name
      final days = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
      return days[dateTime.weekday - 1];
    } else {
      // Older - show date
      return '${dateTime.day}/${dateTime.month}';
    }
  }
}

/// Avatar widget for chat list item
class _ChatListItemAvatar extends StatelessWidget {
  final ConversationEntity conversation;

  const _ChatListItemAvatar({
    required this.conversation,
  });

  @override
  Widget build(BuildContext context) {
    if (conversation.isPrivate && conversation.peerName != null) {
      // Create a temporary user entity for avatar
      final user = UserEntity(
        id: conversation.peerId ?? '',
        username: conversation.peerUsername ?? '',
        name: conversation.peerName!,
        photoUrl: conversation.avatarUrl,
        createdAt: conversation.createdAt,
      );
      return UserAvatar(user: user, radius: 24);
    }

    return CircleAvatar(
      radius: 24,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: Text(
        conversation.displayName[0].toUpperCase(),
        style: const TextStyle(color: Colors.white),
      ),
    );
  }
}
