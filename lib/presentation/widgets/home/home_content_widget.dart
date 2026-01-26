import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../data/datasources/remote/message_remote_datasource.dart';
import '../../../domain/entities/user_entity.dart';
import '../../../features/chat/chat_screen.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/call/call_state.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
import '../../blocs/contacts/contacts_bloc.dart';
import '../../blocs/contacts/contacts_event.dart';
import '../../../core/network/signaling_client.dart';
import '../home/calls_tab_content.dart';
import '../home/chats_tab_content.dart';
import '../home/contacts_tab_content.dart';
import '../home/home_app_bar.dart';
import '../home/home_bottom_navigation.dart';
import '../user/user_search_dialog.dart';
import '../user/profile_dialog.dart';
import 'home_screen_call_handler.dart';
import 'home_screen_fab.dart';

/// Main content widget for home screen
/// Optimized with const constructors and proper widget separation
class HomeContentWidget extends StatelessWidget {
  final UserEntity? user;

  const HomeContentWidget({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => di.sl<CallBloc>(),
        ),
        BlocProvider(
          create: (_) => di.sl<ChatListBloc>(),
        ),
        BlocProvider(
          create: (_) => di.sl<ContactsBloc>(),
        ),
      ],
      child: BlocListener<CallBloc, CallState>(
        listener: (context, state) {
          HomeScreenCallHandler.handleCallState(context, state);
        },
        child: _HomeContentStateful(
          user: user,
        ),
      ),
    );
  }
}

/// Stateful widget for managing selected tab index
class _HomeContentStateful extends StatefulWidget {
  final UserEntity? user;

  const _HomeContentStateful({
    required this.user,
  });

  @override
  State<_HomeContentStateful> createState() => _HomeContentStatefulState();
}

class _HomeContentStatefulState extends State<_HomeContentStateful> {
  int _selectedIndex = 0;

  void _onDestinationSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _HomeScaffold(
      user: widget.user,
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onDestinationSelected,
      onNewChat: () => _showNewChatDialog(context),
      onAddContact: () => _showAddContactDialog(context),
      onProfileTap: () => _showProfileDialog(context),
    );
  }

  void _showNewChatDialog(BuildContext context) {
    final chatListBloc = context.read<ChatListBloc>();
    
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
          Navigator.of(dialogContext).pop();
          _navigateToChatScreen(
            context: context,
            chatListBloc: chatListBloc,
            userId: user.id,
            peerName: user.name,
            username: user.username,
          );
        },
      ),
    );
  }

  void _showAddContactDialog(BuildContext context) {
    final contactsBloc = context.read<ContactsBloc>();
    
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
          Navigator.of(dialogContext).pop();
          // Add contact instead of navigating to chat
          contactsBloc.add(ContactAddRequested(user.id));
          
          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${user.name} добавлен в контакты'),
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
    );
  }

  void _showProfileDialog(BuildContext context) {
    final user = widget.user;
    if (user != null) {
      ProfileDialog.show(context, user);
    }
  }

  void _navigateToChatScreen({
    required BuildContext context,
    required ChatListBloc chatListBloc,
    required String userId,
    required String peerName,
    required String username,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (newContext) => MultiBlocProvider(
          providers: [
            BlocProvider<ChatBloc>(
              create: (_) {
                // Get current user ID from AuthBloc if available
                String? currentUserId;
                try {
                  final authBloc = newContext.read<AuthBloc>();
                  currentUserId = authBloc.state.user?.id;
                } catch (_) {
                  // AuthBloc not in context, will try to get from storage
                }
                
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

/// Scaffold widget for home screen
/// Separated for better optimization
class _HomeScaffold extends StatelessWidget {
  final UserEntity? user;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onNewChat;
  final VoidCallback onAddContact;
  final VoidCallback onProfileTap;

  const _HomeScaffold({
    required this.user,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onNewChat,
    required this.onAddContact,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final authBloc = context.read<AuthBloc>();
    return Scaffold(
      appBar: HomeAppBar(
        user: user,
        onProfileTap: onProfileTap,
        onSettingsTap: () {
          // TODO: Navigate to settings screen
        },
        onLogoutTap: () {
          showDialog(
            context: context,
            builder: (dialogContext) => _LogoutConfirmationDialog(
              onConfirm: () {
                Navigator.of(dialogContext).pop();
                authBloc.add(const AuthLogoutRequested());
              },
            ),
          );
        },
      ),
      body: IndexedStack(
        index: selectedIndex,
        children: [
          ChatsTabContent(onNewChat: onNewChat),
          const CallsTabContent(),
          ContactsTabContent(onAddContact: onAddContact),
        ],
      ),
      bottomNavigationBar: HomeBottomNavigation(
        currentIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
      ),
      floatingActionButton: HomeScreenFab(
        selectedIndex: selectedIndex,
        onNewChat: onNewChat,
        onAddContact: onAddContact,
      ),
    );
  }

}

/// Logout confirmation dialog
class _LogoutConfirmationDialog extends StatelessWidget {
  final VoidCallback onConfirm;

  const _LogoutConfirmationDialog({
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Выход'),
      content: const Text('Вы уверены, что хотите выйти из аккаунта?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: onConfirm,
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
          child: const Text('Выйти'),
        ),
      ],
    );
  }
}
