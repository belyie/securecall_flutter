import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/logger.dart';
import '../../../features/chat/chat_screen.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// Callback for when a message is sent (to update chat list)
typedef OnMessageSent = void Function(String peerId, String message, DateTime timestamp);

/// BLoC for managing chat state
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final SignalingClient _signaling;
  final OnMessageSent? _onMessageSent;
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  String? _currentPeerId;

  ChatBloc({
    required SignalingClient signaling,
    OnMessageSent? onMessageSent,
  })  : _signaling = signaling,
        _onMessageSent = onMessageSent,
        super(const ChatState.initial()) {
    on<ChatMessagesLoadRequested>(_onMessagesLoadRequested);
    on<ChatMessageSendRequested>(_onMessageSendRequested);
    on<ChatMessageReceived>(_onMessageReceived);
    on<ChatScrollToBottomRequested>(_onScrollToBottomRequested);

    _initSignaling();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      if (message.type == SignalingMessageType.chatMessage) {
        add(ChatMessageReceived(
          from: message.from ?? 'unknown',
          content: (message.payload as Map<String, dynamic>?)?['content'] as String? ?? '',
          timestamp: message.timestamp,
        ));
      }
    });
  }

  Future<void> _onMessagesLoadRequested(
    ChatMessagesLoadRequested event,
    Emitter<ChatState> emit,
  ) async {
    _currentPeerId = event.peerId;
    emit(const ChatState.loading());

    // TODO: Load messages from server
    // For now, just emit empty list
    await Future.delayed(const Duration(milliseconds: 300));
    emit(const ChatState.loaded([]));
  }

  Future<void> _onMessageSendRequested(
    ChatMessageSendRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final timestamp = DateTime.now();
      
      // Optimistic update
      final message = ChatMessage(
        id: timestamp.millisecondsSinceEpoch.toString(),
        senderId: 'me', // TODO: Get actual user ID
        content: event.content,
        timestamp: timestamp,
        isMe: true,
      );

      emit(ChatState.loaded([...state.messages, message]));

      // Send via signaling
      _signaling.sendChatMessage(event.peerId, event.content);

      // Notify chat list about sent message
      _onMessageSent?.call(event.peerId, event.content, timestamp);
    } catch (e) {
      AppLogger.error('Failed to send message', e);
      emit(ChatState.error('Ошибка отправки сообщения: $e'));
    }
  }

  void _onScrollToBottomRequested(
    ChatScrollToBottomRequested event,
    Emitter<ChatState> emit,
  ) {
    // Scroll logic is handled in UI, but we can emit a state change if needed
    // For now, just keep current state
    emit(state);
  }

  void _onMessageReceived(
    ChatMessageReceived event,
    Emitter<ChatState> emit,
  ) {
    // Only add message if it's for current peer
    if (_currentPeerId != null && event.from != _currentPeerId) {
      return;
    }

    final message = ChatMessage(
      id: event.timestamp.toString(),
      senderId: event.from,
      content: event.content,
      timestamp: DateTime.fromMillisecondsSinceEpoch(event.timestamp * 1000),
      isMe: false,
      isDelivered: true,
    );

    emit(ChatState.loaded([...state.messages, message]));
  }

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    return super.close();
  }
}
