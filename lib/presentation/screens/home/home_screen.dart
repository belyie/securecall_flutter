import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/home/calls_tab_content.dart';
import '../../widgets/home/chats_tab_content.dart';
import '../../widgets/home/contacts_tab_content.dart';
import '../../widgets/home/home_app_bar.dart';
import '../../widgets/home/home_bottom_navigation.dart';

/// Home screen - main authenticated screen with bottom navigation
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AuthBloc, AuthState, UserEntity?>(
      selector: (state) => state.user,
      builder: (context, user) {
        return _HomeContent(user: user);
      },
    );
  }
}

/// Home content - StatefulWidget only for tab index management
class _HomeContent extends StatefulWidget {
  final UserEntity? user;

  const _HomeContent({required this.user});

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  int _selectedIndex = 0;

  void _onDestinationSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _onLogout() {
    _showLogoutConfirmation();
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (dialogContext) => LogoutConfirmationDialog(
        onConfirm: () {
          Navigator.of(dialogContext).pop();
          context.read<AuthBloc>().add(const AuthLogoutRequested());
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HomeAppBar(
        user: widget.user,
        onProfileTap: _onProfileTap,
        onSettingsTap: _onSettingsTap,
        onLogoutTap: _onLogout,
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: const [
          ChatsTabContent(),
          CallsTabContent(),
          ContactsTabContent(),
        ],
      ),
      bottomNavigationBar: HomeBottomNavigation(
        currentIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
      ),
      floatingActionButton: _buildFab(),
    );
  }

  Widget? _buildFab() {
    switch (_selectedIndex) {
      case 0: // Chats
        return const _NewChatFab();
      case 2: // Contacts
        return const _AddContactFab();
      default:
        return null;
    }
  }

  void _onProfileTap() {
    // TODO: Navigate to profile screen
  }

  void _onSettingsTap() {
    // TODO: Navigate to settings screen
  }
}

/// FAB for new chat
class _NewChatFab extends StatelessWidget {
  const _NewChatFab();

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'new_chat',
      onPressed: () {
        // TODO: Open new chat dialog
      },
      child: const Icon(Icons.chat),
    );
  }
}

/// FAB for add contact
class _AddContactFab extends StatelessWidget {
  const _AddContactFab();

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'add_contact',
      onPressed: () {
        // TODO: Open add contact dialog
      },
      child: const Icon(Icons.person_add),
    );
  }
}

/// Logout confirmation dialog
class LogoutConfirmationDialog extends StatelessWidget {
  final VoidCallback onConfirm;

  const LogoutConfirmationDialog({
    super.key,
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
