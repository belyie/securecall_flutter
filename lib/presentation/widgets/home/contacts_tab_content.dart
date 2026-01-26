import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/localization/app_strings.dart';
import '../../../domain/entities/contact_entity.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/chat_list/chat_list_bloc.dart';
import '../../blocs/contacts/contacts_bloc.dart';
import '../../blocs/contacts/contacts_event.dart';
import '../../blocs/contacts/contacts_state.dart';
import '../../screens/chat/chat_screen_providers.dart';
import '../common/empty_state.dart';
import '../common/user_avatar.dart';
import '../common/error_snackbar.dart';

/// Contacts tab content widget
class ContactsTabContent extends StatefulWidget {
  final VoidCallback? onAddContact;

  const ContactsTabContent({
    super.key,
    this.onAddContact,
  });

  @override
  State<ContactsTabContent> createState() => _ContactsTabContentState();
}

class _ContactsTabContentState extends State<ContactsTabContent> {
  late final ContactsBloc _contactsBloc;
  late final ChatListBloc _chatListBloc;
  late final AuthBloc _authBloc;
  bool _hasLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cache bloc instances once
    _contactsBloc = context.read<ContactsBloc>();
    _chatListBloc = context.read<ChatListBloc>();
    _authBloc = context.read<AuthBloc>();
    
    // Load contacts on first build
    if (!_hasLoaded) {
      _hasLoaded = true;
      _contactsBloc.add(const ContactsLoadRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ContactsBloc, ContactsState>(
      bloc: _contactsBloc,
      listener: (context, state) {
        if (state.status == ContactsStatus.error && state.errorMessage != null) {
          AppSnackBar.showError(context, state.errorMessage!);
        }
      },
      child: BlocBuilder<ContactsBloc, ContactsState>(
        bloc: _contactsBloc,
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
                onPressed: () => _contactsBloc.add(const ContactsLoadRequested()),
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
              action: widget.onAddContact != null
                  ? FilledButton.icon(
                      onPressed: widget.onAddContact,
                      icon: const Icon(Icons.person_add),
                      label: const Text(AppStrings.addContact),
                    )
                  : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _contactsBloc.add(const ContactsRefreshRequested());
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: state.contacts.length,
              itemBuilder: (context, index) {
                final contact = state.contacts[index];
                return _ContactListItem(
                  contact: contact,
                  onTap: () => _navigateToChatScreen(
                    userId: contact.user.id,
                    peerName: contact.user.name,
                    username: contact.user.username,
                  ),
                  onNavigateToChat: _navigateToChatScreen,
                  onRemove: () => _contactsBloc.add(
                    ContactRemoveRequested(contact.user.id),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _navigateToChatScreen({
    required String userId,
    required String peerName,
    required String username,
  }) {
    final conversation = ConversationEntity(
      id: userId,
      type: 'private',
      peerId: userId,
      peerName: peerName,
      peerUsername: username,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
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

/// Contact list item widget
class _ContactListItem extends StatelessWidget {
  final ContactEntity contact;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final void Function({required String userId, required String peerName, required String username})? onNavigateToChat;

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
                  userId: contact.user.id,
                  peerName: contact.user.name,
                  username: contact.user.username,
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
