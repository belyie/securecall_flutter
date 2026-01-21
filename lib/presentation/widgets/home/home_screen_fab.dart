import 'package:flutter/material.dart';

/// Floating Action Button for home screen
/// Changes based on selected tab
class HomeScreenFab extends StatelessWidget {
  final int selectedIndex;
  final VoidCallback onNewChat;
  final VoidCallback onAddContact;

  const HomeScreenFab({
    super.key,
    required this.selectedIndex,
    required this.onNewChat,
    required this.onAddContact,
  });

  @override
  Widget build(BuildContext context) {
    switch (selectedIndex) {
      case 0: // Chats
        return FloatingActionButton(
          heroTag: 'new_chat',
          onPressed: onNewChat,
          child: const Icon(Icons.chat),
        );
      case 2: // Contacts
        return FloatingActionButton(
          heroTag: 'add_contact',
          onPressed: onAddContact,
          child: const Icon(Icons.person_add),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
