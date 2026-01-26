import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../core/localization/app_strings.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/logger.dart';
import '../../../data/datasources/remote/message_remote_datasource.dart';
import '../../../domain/entities/contact_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
import '../../blocs/contacts/contacts_bloc.dart';
import '../../blocs/contacts/contacts_event.dart';
import '../../blocs/contacts/contacts_state.dart';
import '../../../features/chat/chat_screen.dart';
import '../common/empty_state.dart';
import '../common/user_avatar.dart';
import '../common/error_snackbar.dart';

/// Contacts tab content widget
class ContactsTabContent extends StatelessWidget {
  final VoidCallback? onAddContact;

  const ContactsTabContent({
    super.key,
    this.onAddContact,
  });

  @override
  Widget build(BuildContext context) {
    // Load contacts when widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        context.read<ContactsBloc>().add(const ContactsLoadRequested());
      } catch (_) {
        // ContactsBloc not in context yet
      }
    });
    
    return BlocListener<ContactsBloc, ContactsState>(
      listener: (context, state) {
        if (state.status == ContactsStatus.error && state.errorMessage != null) {
          AppSnackBar.showError(context, state.errorMessage!);
        }
      },
      child: BlocBuilder<ContactsBloc, ContactsState>(
        builder: (context, state) {
          if (state.status == ContactsStatus.initial ||
              state.status == ContactsStatus.loading ||
              state.status == ContactsStatus.adding) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.status == ContactsStatus.error && state.contacts.isEmpty) {
            return EmptyState(
              icon: Icons.error_outline,
              title: 'Ошибка загрузки',
              subtitle: state.errorMessage ?? 'Не удалось загрузить контакты',
              action: ElevatedButton.icon(
                onPressed: () {
                  context.read<ContactsBloc>().add(const ContactsLoadRequested());
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            );
          }

          if (state.contacts.isEmpty) {
            return EmptyState(
              icon: Icons.people_outline,
              title: AppStrings.noContactsTitle,
              subtitle: AppStrings.noContactsSubtitle,
              action: onAddContact != null
                  ? FilledButton.icon(
                      onPressed: onAddContact,
                      icon: const Icon(Icons.person_add),
                      label: const Text(AppStrings.addContact),
                    )
                  : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              context.read<ContactsBloc>().add(const ContactsRefreshRequested());
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: state.contacts.length,
              itemBuilder: (context, index) {
                final contact = state.contacts[index];
                return _ContactListItem(
                  contact: contact,
                  onTap: () {
                    _navigateToChatScreen(
                      context: context,
                      userId: contact.user.id,
                      peerName: contact.user.name,
                      username: contact.user.username,
                    );
                  },
                  onNavigateToChat: (userId, peerName, username) {
                    _navigateToChatScreen(
                      context: context,
                      userId: userId,
                      peerName: peerName,
                      username: username,
                    );
                  },
                  onRemove: () {
                    context.read<ContactsBloc>().add(
                          ContactRemoveRequested(contact.user.id),
                        );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _navigateToChatScreen({
    required BuildContext context,
    required String userId,
    required String peerName,
    required String username,
  }) {
    // Get ChatListBloc from context BEFORE navigation
    // This context should have access to ChatListBloc from HomeContentWidget
    ChatListBloc? chatListBloc;
    try {
      chatListBloc = context.read<ChatListBloc>();
    } catch (e) {
      // If ChatListBloc is not in context, log warning
      // This should not happen if ContactsTabContent is used within HomeContentWidget
      AppLogger.warning('ChatListBloc not found in context: $e');
    }

    // Store reference to use in callback
    final chatListBlocRef = chatListBloc;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (newContext) => MultiBlocProvider(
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
                
                final chatBloc = ChatBloc(
                  signaling: di.sl<SignalingClient>(),
                  messageDataSource: di.sl<MessageRemoteDataSource>(),
                  currentUserId: currentUserId,
                  onMessageSent: (peerId, message, timestamp) {
                    // Use the ChatListBloc from the original context
                    if (chatListBlocRef != null) {
                      chatListBlocRef.add(
                        ChatListMessageSent(
                          peerId: peerId,
                          message: message,
                          timestamp: timestamp,
                        ),
                      );
                    } else {
                      // Fallback: try to get from new context
                      try {
                        final bloc = newContext.read<ChatListBloc>();
                        bloc.add(
                          ChatListMessageSent(
                            peerId: peerId,
                            message: message,
                            timestamp: timestamp,
                          ),
                        );
                      } catch (e) {
                        AppLogger.warning('Could not update chat list after sending message: $e');
                      }
                    }
                  },
                );
                chatBloc.add(ChatMessagesLoadRequested(peerId: userId));
                return chatBloc;
              },
            ),
            BlocProvider<CallBloc>(
              create: (_) => di.sl<CallBloc>(),
            ),
          ],
          child: ChatScreen(
            peerId: userId,
            peerName: peerName,
            username: username,
            onVideoCall: () {
              final callBloc = newContext.read<CallBloc>();
              callBloc.add(
                CallStartRequested(
                  peerId: userId,
                  peerName: peerName,
                  isVideo: true,
                ),
              );
            },
            onAudioCall: () {
              final callBloc = newContext.read<CallBloc>();
              callBloc.add(
                CallStartRequested(
                  peerId: userId,
                  peerName: peerName,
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

/// Contact list item widget
class _ContactListItem extends StatelessWidget {
  final ContactEntity contact;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final Function(String userId, String peerName, String username)? onNavigateToChat;

  const _ContactListItem({
    required this.contact,
    this.onTap,
    this.onRemove,
    this.onNavigateToChat,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: ListTile(
        leading: UserAvatar(
          user: contact.user,
          radius: 24,
        ),
        title: Text(
          contact.user.name,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text('@${contact.user.username}'),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert),
          onPressed: () {
            _showContactMenu(context);
          },
        ),
        onTap: onTap,
      ),
    );
  }

  void _showContactMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('Написать сообщение'),
              onTap: () {
                Navigator.pop(context);
                onNavigateToChat?.call(
                  contact.user.id,
                  contact.user.name,
                  contact.user.username,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.call),
              title: const Text('Позвонить'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Start call
              },
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Профиль'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Show profile
              },
            ),
            if (onRemove != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Удалить из контактов', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _showRemoveConfirmation(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showRemoveConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить контакт?'),
        content: Text('Вы уверены, что хотите удалить ${contact.user.name} из контактов?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onRemove?.call();
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }
}
