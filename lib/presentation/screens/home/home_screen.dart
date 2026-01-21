import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/user_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/home/home_content_widget.dart';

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

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => di.sl<CallBloc>(),
      child: BlocListener<CallBloc, CallState>(
        listener: (context, state) {
          if (state.status == CallStateStatus.ringing && state.isIncoming) {
            _showIncomingCallDialog(context, state);
          } else if (state.status == CallStateStatus.connecting ||
              state.status == CallStateStatus.connected) {
            if (state.peerId != null && state.peerName != null) {
              _navigateToCallScreen(
                peerId: state.peerId!,
                peerName: state.peerName!,
                isVideo: state.isVideo,
                isIncoming: state.isIncoming,
              );
            }
          }
        },
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return Scaffold(
      appBar: HomeAppBar(
        user: widget.user,
        onProfileTap: _onProfileTap,
        onSettingsTap: _onSettingsTap,
        onLogoutTap: _onLogout,
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ChatsTabContent(
            onNewChat: _showNewChatDialog,
          ),
          const CallsTabContent(),
          ContactsTabContent(
            onAddContact: _showAddContactDialog,
          ),
        ],
      ),
      bottomNavigationBar: HomeBottomNavigation(
        currentIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
      ),
      floatingActionButton: _buildFab(),
    );
  }

  void _showIncomingCallDialog(BuildContext context, CallState state) {
    if (state.peerId == null || state.peerName == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _IncomingCallDialog(
        callerId: state.peerId!,
        callerName: state.peerName!,
        isVideo: state.isVideo,
        onAccept: () {
          Navigator.of(dialogContext).pop();
          context.read<CallBloc>().add(
                CallAcceptRequested(isVideo: state.isVideo),
              );
        },
        onReject: () {
          Navigator.of(dialogContext).pop();
          context.read<CallBloc>().add(const CallRejectRequested());
        },
      ),
    );
  }

  void _navigateToCallScreen({
    required String peerId,
    required String peerName,
    required bool isVideo,
    required bool isIncoming,
  }) {
    final webrtcService = di.sl<WebRTCService>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BlocProvider.value(
          value: context.read<CallBloc>(),
          child: CallScreen(
            webrtcService: webrtcService,
            peerName: peerName,
            isVideo: isVideo,
            isIncoming: isIncoming,
          ),
        ),
      ),
    );
  }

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
  Widget? _buildFab() {
    switch (_selectedIndex) {
      case 0: // Chats
        return _NewChatFab(onPressed: _showNewChatDialog);
      case 2: // Contacts
        return _AddContactFab(onPressed: _showAddContactDialog);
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

/// FAB for new chat
class _NewChatFab extends StatelessWidget {
  final VoidCallback onPressed;
  
  const _NewChatFab({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'new_chat',
      onPressed: onPressed,
      child: const Icon(Icons.chat),
    );
  }
}

/// FAB for add contact
class _AddContactFab extends StatelessWidget {
  final VoidCallback onPressed;
  
  const _AddContactFab({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'add_contact',
      onPressed: onPressed,
      child: const Icon(Icons.person_add),
    );
  }
}

/// Incoming call dialog
class _IncomingCallDialog extends StatelessWidget {
  final String callerId;
  final String callerName;
  final bool isVideo;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _IncomingCallDialog({
    required this.callerId,
    required this.callerName,
    required this.isVideo,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                callerId[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Входящий ${isVideo ? 'видео' : 'аудио'} звонок',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              callerName,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Reject button
                FloatingActionButton(
                  heroTag: 'reject_call',
                  onPressed: onReject,
                  backgroundColor: Colors.red,
                  child: const Icon(Icons.call_end, color: Colors.white),
                ),
                // Accept button
                FloatingActionButton(
                  heroTag: 'accept_call',
                  onPressed: onAccept,
                  backgroundColor: Colors.green,
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.call,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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
