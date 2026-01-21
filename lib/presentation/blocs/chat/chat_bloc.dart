import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/logger.dart';
import '../../../features/chat/chat_screen.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// BLoC for managing chat state
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final SignalingClient _signaling;
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  String? _currentPeerId;

  ChatBloc({
    required SignalingClient signaling,
  })  : _signaling = signaling,
        super(const ChatState.initial()) {
    on<ChatMessagesLoadRequested>(_onMessagesLoadRequested);
    on<ChatMessageSendRequested>(_onMessageSendRequested);
    on<ChatMessageReceived>(_onMessageReceived);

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
      // Optimistic update
      final message = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: 'me', // TODO: Get actual user ID
        content: event.content,
        timestamp: DateTime.now(),
        isMe: true,
      );

      emit(ChatState.loaded([...state.messages, message]));

      // Send via signaling
      _signaling.sendChatMessage(event.peerId, event.content);
    } catch (e) {
      AppLogger.error('Failed to send message', e);
      emit(ChatState.error('Ошибка отправки сообщения: $e'));
    }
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
