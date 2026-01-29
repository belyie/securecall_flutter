import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../domain/entities/conversation_entity.dart';
import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_state.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/chat_list/chat_list_event.dart';
import '../../blocs/contacts/contacts_bloc.dart';
import '../../blocs/contacts/contacts_event.dart';
import '../../screens/chat/chat_screen_providers.dart';
import '../../blocs/calls/calls_bloc.dart';
import '../../blocs/calls/calls_event.dart';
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
        BlocProvider(create: (_) => di.sl<CallBloc>()),
        BlocProvider(create: (_) => di.sl<ChatListBloc>()),
        BlocProvider(create: (_) => di.sl<CallsBloc>()),
        BlocProvider(create: (_) => di.sl<ContactsBloc>()),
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
  
  late final ChatListBloc _chatListBloc;
  late final AuthBloc _authBloc;
  late final ContactsBloc _contactsBloc;
  late final CallsBloc _callsBloc;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chatListBloc = context.read<ChatListBloc>();
    _authBloc = context.read<AuthBloc>();
    _contactsBloc = context.read<ContactsBloc>();
    _callsBloc = context.read<CallsBloc>();
  }

  void _onDestinationSelected(int index) {
    final previousIndex = _selectedIndex;
    setState(() => _selectedIndex = index);
    if (index == previousIndex) return;
    if (index == 0) {
      _chatListBloc.add(const ChatListRefreshRequested());
    } else if (index == 1) {
      _callsBloc.add(const CallsLoadRequested());
    } else if (index == 2) {
      _contactsBloc.add(const ContactsRefreshRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    return _HomeScaffold(
      user: widget.user,
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onDestinationSelected,
      onNewChat: _showNewChatDialog,
      onAddContact: _showAddContactDialog,
      onProfileTap: _showProfileDialog,
      authBloc: _authBloc,
    );
  }

  void _showNewChatDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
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

  void _showAddContactDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => UserSearchDialog(
        onUserSelected: (user) {
          Navigator.of(dialogContext).pop();
          _contactsBloc.add(ContactAddRequested(user.id));
          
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
    final now = DateTime.now();
    final conversation = ConversationEntity(
      id: userId,
      type: 'private',
      peerId: userId,
      peerName: peerName,
      peerUsername: username,
      createdAt: now,
      updatedAt: now,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreenProviders(
          conversation: conversation,
          chatListBloc: _chatListBloc,
          currentUserId: _authBloc.state.user?.id,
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
  final AuthBloc authBloc;

  const _HomeScaffold({
    required this.user,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onNewChat,
    required this.onAddContact,
    required this.onProfileTap,
    required this.authBloc,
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
