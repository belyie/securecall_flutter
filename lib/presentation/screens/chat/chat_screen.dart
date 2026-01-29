import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/call/call_bloc.dart';
import '../../blocs/call/call_event.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat/chat_message.dart';
import '../../blocs/chat/chat_state.dart';

/// Chat screen with its own state and bloc initialization
class ChatScreen extends StatefulWidget {
  final String peerId;
  final String peerName;
  final String username;

  const ChatScreen({
    super.key,
    required this.peerId,
    required this.peerName,
    required this.username,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _previousMessageCount = 0;

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(ChatBloc chatBloc) {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();

    chatBloc.add(
      ChatMessageSendRequested(
        peerId: widget.peerId,
        content: text,
      ),
    );

    _scrollToBottom();
  }

  /// Scrolls to the bottom of the message list. Uses a short delay so the
  /// list has laid out (e.g. after a new message). For lazy-loading older
  /// messages we only scroll when a new message is added at the end, not when
  /// messages are prepended.
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (!mounted) return;
        if (_scrollController.hasClients) {
          final maxExtent = _scrollController.position.maxScrollExtent;
          _scrollController.animateTo(
            maxExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // Get all bloc instances once at the start
    final theme = Theme.of(context);
    final chatBloc = context.read<ChatBloc>();
    final callBloc = context.read<CallBloc>();

    return BlocListener<ChatBloc, ChatState>(
      listener: (context, state) {
        // Scroll to bottom on initial load or when a new incoming message is added at the end.
        // Do not scroll when we prepend older messages (lazy load).
        if (state.status != ChatStatus.loaded || state.messages.isEmpty) {
          _previousMessageCount = state.messages.length;
          return;
        }
        final count = state.messages.length;
        // Initial load, or exactly one new message at the end (incoming) -> scroll. Lazy load adds many at top -> don't scroll.
        final shouldScroll = _previousMessageCount == 0 ||
            (count == _previousMessageCount + 1 && !state.messages.last.isMe);
        _previousMessageCount = count;
        if (shouldScroll) _scrollToBottom();
      },
      child: BlocBuilder<ChatBloc, ChatState>(
        builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    widget.peerName[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.peerName,
                        style: const TextStyle(fontSize: 16),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.lock,
                            size: 12,
                            color: Colors.green[400],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '@${widget.username}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[400],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.videocam),
                onPressed: () {
                  callBloc.add(CallStartRequested(
                    peerId: widget.peerId,
                    peerName: widget.peerName,
                    isVideo: true,
                  ));
                },
              ),
              IconButton(
                icon: const Icon(Icons.call),
                onPressed: () {
                  callBloc.add(CallStartRequested(
                    peerId: widget.peerId,
                    peerName: widget.peerName,
                    isVideo: false,
                  ));
                },
              ),
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {
                  // TODO: Show menu
                },
              ),
            ],
          ),
          body: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                // Messages list
                Expanded(
                  child: state.status == ChatStatus.loading
                    ? const Center(child: CircularProgressIndicator())
                    : state.messages.isEmpty
                        ? const _EmptyState()
                        : _MessagesList(
                            messages: state.messages,
                            scrollController: _scrollController,
                            onFormatDate: _formatDate,
                            onIsSameDay: _isSameDay,
                            onFormatTime: _formatTime,
                          ),
              ),
              // Encryption info banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: theme.colorScheme.surface,
                child: Row(
                  children: [
                    Icon(
                      Icons.enhanced_encryption,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Messages are end-to-end encrypted. No one outside of this chat can read them.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[500],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Input field
                _InputField(
                  messageController: _messageController,
                  onSendMessage: () => _sendMessage(chatBloc),
                ),
              ],
            ),
          ),
        );
        },
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (_isSameDay(date, now)) {
      return 'Today';
    }
    if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: Colors.grey[600],
          ),
          const SizedBox(height: 16),
          Text(
            'No messages yet',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Send a message to start the conversation',
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessagesList extends StatelessWidget {
  final List<ChatMessage> messages;
  final ScrollController scrollController;
  final String Function(DateTime) onFormatDate;
  final bool Function(DateTime, DateTime) onIsSameDay;
  final String Function(DateTime) onFormatTime;

  const _MessagesList({
    required this.messages,
    required this.scrollController,
    required this.onFormatDate,
    required this.onIsSameDay,
    required this.onFormatTime,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final showDate = index == 0 ||
            !onIsSameDay(messages[index - 1].timestamp, message.timestamp);

        return Column(
          children: [
            if (showDate)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  onFormatDate(message.timestamp),
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 12,
                  ),
                ),
              ),
            _MessageBubble(
              message: message,
              onFormatTime: onFormatTime,
            ),
          ],
        );
      },
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String Function(DateTime) onFormatTime;

  const _MessageBubble({
    required this.message,
    required this.onFormatTime,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: message.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: message.isMe
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(message.isMe ? 16 : 4),
            bottomRight: Radius.circular(message.isMe ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.content,
              style: TextStyle(
                color: message.isMe ? Colors.white : Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  onFormatTime(message.timestamp),
                  style: TextStyle(
                    color: message.isMe
                        ? Colors.white.withValues(alpha: 0.7)
                        : Colors.grey[500],
                    fontSize: 10,
                  ),
                ),
                if (message.isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    message.isRead
                        ? Icons.done_all
                        : message.isDelivered
                            ? Icons.done_all
                            : Icons.done,
                    size: 14,
                    color: message.isRead
                        ? Colors.blue[300]
                        : Colors.white.withValues(alpha: 0.7),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController messageController;
  final VoidCallback onSendMessage;

  const _InputField({
    required this.messageController,
    required this.onSendMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Colors.grey[800]!,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.attach_file),
              onPressed: () {
                // TODO: Attach file
              },
            ),
            Expanded(
              child: TextField(
                controller: messageController,
                decoration: InputDecoration(
                  hintText: 'Message',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                onSubmitted: (_) => onSendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: onSendMessage,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
