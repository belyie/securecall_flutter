import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../domain/entities/user_entity.dart';
import '../../../features/chat/chat_screen.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/call/call_state.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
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
class HomeContentWidget extends StatefulWidget {
  final UserEntity? user;

  const HomeContentWidget({
    super.key,
    required this.user,
  });

  @override
  State<HomeContentWidget> createState() => _HomeContentWidgetState();
}

class _HomeContentWidgetState extends State<HomeContentWidget> {
  int _selectedIndex = 0;

  void _onDestinationSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => di.sl<CallBloc>(),
      child: BlocListener<CallBloc, CallState>(
        listener: (context, state) {
          HomeScreenCallHandler.handleCallState(context, state);
        },
        child: _HomeScaffold(
          user: widget.user,
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onDestinationSelected,
          onNewChat: _showNewChatDialog,
          onAddContact: _showAddContactDialog,
          onProfileTap: _showProfileDialog,
        ),
      ),
    );
  }

  void _showNewChatDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
          _navigateToChatScreen(
            userId: user.id,
            peerName: user.name,
            username: user.username,
          );
        },
      ),
    );
  }

  void _showAddContactDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
          _showContactActions(user);
        },
      ),
    );
  }

  void _showContactActions(UserEntity user) {
    showDialog(
      context: context,
      builder: (dialogContext) => _ContactActionDialog(
        userName: user.name,
        onCall: (isVideo) {
          Navigator.of(dialogContext).pop();
          context.read<CallBloc>().add(
                CallStartRequested(
                  peerId: user.id,
                  peerName: user.name,
                  isVideo: isVideo,
                ),
              );
        },
        onChat: () {
          Navigator.of(dialogContext).pop();
          _navigateToChatScreen(
            userId: user.id,
            peerName: user.name,
            username: user.username,
          );
        },
      ),
    );
  }

  void _showProfileDialog() {
    final user = widget.user;
    if (user != null) {
      ProfileDialog.show(context, user);
    }
  }

  void _navigateToChatScreen({
    required String userId,
    required String peerName,
    required String username,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BlocProvider(
          create: (_) => di.sl<ChatBloc>()
            ..add(ChatMessagesLoadRequested(peerId: userId)),
          child: ChatScreen(
            peerId: userId,
            peerName: peerName,
            username: username,
            onVideoCall: () {
              context.read<CallBloc>().add(
                    CallStartRequested(
                      peerId: userId,
                      peerName: peerName,
                      isVideo: true,
                    ),
                  );
            },
            onAudioCall: () {
              context.read<CallBloc>().add(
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
    return Scaffold(
      appBar: HomeAppBar(
        user: user,
        onProfileTap: onProfileTap,
        onSettingsTap: () {
          // TODO: Navigate to settings screen
        },
        onLogoutTap: () {
          _showLogoutConfirmation(context);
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

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => _LogoutConfirmationDialog(
        onConfirm: () {
          Navigator.of(dialogContext).pop();
          context.read<AuthBloc>().add(const AuthLogoutRequested());
        },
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

/// Contact action dialog
/// Optimized with const constructor
class _ContactActionDialog extends StatelessWidget {
  final String userName;
  final ValueChanged<bool> onCall;
  final VoidCallback onChat;

  const _ContactActionDialog({
    required this.userName,
    required this.onCall,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(userName),
      content: const Text('Выберите действие'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        TextButton.icon(
          onPressed: onChat,
          icon: const Icon(Icons.chat),
          label: const Text('Чат'),
        ),
        TextButton.icon(
          onPressed: () => onCall(false),
          icon: const Icon(Icons.call),
          label: const Text('Звонок'),
        ),
        TextButton.icon(
          onPressed: () => onCall(true),
          icon: const Icon(Icons.videocam),
          label: const Text('Видео'),
        ),
      ],
    );
  }
}
