import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../common/empty_state.dart';

/// Chats tab content widget
class ChatsTabContent extends StatelessWidget {
  final VoidCallback? onNewChat;

  const ChatsTabContent({
    super.key,
    this.onNewChat,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: Replace with actual chat list from BLoC
    return EmptyState(
      icon: Icons.chat_bubble_outline,
      title: AppStrings.noChatsTitle,
      subtitle: AppStrings.noChatsSubtitle,
      action: onNewChat != null
          ? FilledButton.icon(
              onPressed: onNewChat,
              icon: const Icon(Icons.add),
              label: const Text(AppStrings.startChat),
            )
          : null,
    );
  }
}
