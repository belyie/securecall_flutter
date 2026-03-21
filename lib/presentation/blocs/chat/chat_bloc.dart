import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../core/utils/logger.dart';
import '../../../domain/entities/message_entity.dart';
import '../../../domain/usecases/message/get_messages_usecase.dart';
import '../../../domain/usecases/message/mark_conversation_as_read_usecase.dart';
import '../../../domain/entities/message_type.dart';
import '../../../domain/usecases/message/send_message_usecase.dart';
import '../../../domain/usecases/message/send_voice_message_usecase.dart';
import 'chat_message.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// Callback for when a message is sent (to update chat list)
typedef OnMessageSent = void Function(String peerId, String message, DateTime timestamp);

/// Callback for when conversation is marked as read (to update chat list unread count)
typedef OnConversationMarkedAsRead = void Function(String peerId);

/// BLoC for chat screen - depends only on use cases and signaling (SRP, DIP)
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final GetMessagesUseCase _getMessagesUseCase;
  final SendMessageUseCase _sendMessageUseCase;
  final SendVoiceMessageUseCase _sendVoiceMessageUseCase;
  final MarkConversationAsReadUseCase _markConversationAsReadUseCase;
  final SignalingClient _signaling;
  final OnMessageSent? _onMessageSent;
  final OnConversationMarkedAsRead? _onConversationMarkedAsRead;
  final String? _currentUserId;
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  String? _currentPeerId;

  ChatBloc({
    required GetMessagesUseCase getMessagesUseCase,
    required SendMessageUseCase sendMessageUseCase,
    required SendVoiceMessageUseCase sendVoiceMessageUseCase,
    required MarkConversationAsReadUseCase markConversationAsReadUseCase,
    required SignalingClient signaling,
    OnMessageSent? onMessageSent,
    OnConversationMarkedAsRead? onConversationMarkedAsRead,
    String? currentUserId,
  })  : _getMessagesUseCase = getMessagesUseCase,
        _sendMessageUseCase = sendMessageUseCase,
        _sendVoiceMessageUseCase = sendVoiceMessageUseCase,
        _markConversationAsReadUseCase = markConversationAsReadUseCase,
        _signaling = signaling,
        _onMessageSent = onMessageSent,
        _onConversationMarkedAsRead = onConversationMarkedAsRead,
        _currentUserId = currentUserId,
        super(const ChatState.initial()) {
    on<ChatMessagesLoadRequested>(_onMessagesLoadRequested);
    on<ChatMessageSendRequested>(_onMessageSendRequested);
    on<ChatVoiceMessageSendRequested>(_onVoiceMessageSendRequested);
    on<ChatMessageReceived>(_onMessageReceived);
    on<ChatScrollToBottomRequested>(_onScrollToBottomRequested);
    _initSignaling();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      if (message.type == SignalingMessageType.chatMessage) {
        final payload = message.payload as Map<String, dynamic>?;
        final base64Content = payload?['content'] as String? ?? '';
        final decodedContent = _decodeBase64Content(base64Content);
        add(ChatMessageReceived(
          from: message.from ?? 'unknown',
          content: decodedContent,
          timestamp: message.timestamp,
          mediaFileId: payload?['media_file_id'] as String?,
          messageType: payload?['message_type'] as String?,
        ));
      }
    });
  }

  static String _decodeBase64Content(String base64Content) {
    if (base64Content.isEmpty) return base64Content;
    try {
      return utf8.decode(base64Decode(base64Content));
    } catch (e) {
      AppLogger.warning('Failed to decode base64 content, using as-is: $e');
      return base64Content;
    }
  }

  ChatMessage _entityToChatMessage(MessageEntity entity) {
    final isMe = _currentUserId != null && entity.senderId == _currentUserId;
    return ChatMessage(
      id: entity.id,
      senderId: entity.senderId,
      content: entity.content,
      timestamp: entity.timestamp,
      isMe: isMe,
      isDelivered: entity.isDelivered,
      isRead: entity.isRead,
      messageType: entity.messageType,
      mediaFileId: entity.mediaFileId,
    );
  }

  Future<void> _onMessagesLoadRequested(
    ChatMessagesLoadRequested event,
    Emitter<ChatState> emit,
  ) async {
    final isLazyLoading = event.before != null;
    if (!isLazyLoading) {
      _currentPeerId = event.peerId;
      emit(const ChatState.loading());
    }

    final result = await _getMessagesUseCase(GetMessagesParams(
      peerId: event.peerId,
      limit: 50,
      before: event.before,
    ));

    await result.fold(
      (failure) async {
        if (!isLazyLoading && !emit.isDone) {
          emit(ChatState.error(ErrorFormatter.format(failure.message)));
        }
      },
      (entities) async {
        final newMessages = entities.map(_entityToChatMessage).toList();
        List<ChatMessage> finalMessages;
        if (isLazyLoading) {
          final reversed = newMessages.reversed.toList();
          finalMessages = [...reversed, ...state.messages];
        } else {
          finalMessages = newMessages.reversed.toList();
        }
        final seenIds = <String>{};
        finalMessages = finalMessages.where((msg) {
          if (seenIds.contains(msg.id)) return false;
          seenIds.add(msg.id);
          return true;
        }).toList();
        if (!emit.isDone) emit(ChatState.loaded(finalMessages));

        if (!isLazyLoading) {
          final markResult = await _markConversationAsReadUseCase(
            MarkConversationAsReadParams(peerId: event.peerId),
          );
          markResult.fold(
            (e) => AppLogger.warning('Failed to mark conversation as read: $e'),
            (_) => _onConversationMarkedAsRead?.call(event.peerId),
          );
        }
      },
    );
  }

  Future<void> _onMessageSendRequested(
    ChatMessageSendRequested event,
    Emitter<ChatState> emit,
  ) async {
    final timestamp = DateTime.now();
    final tempMessage = ChatMessage(
      id: 'temp_${timestamp.millisecondsSinceEpoch}',
      senderId: _currentUserId ?? 'me',
      content: event.content,
      timestamp: timestamp,
      isMe: true,
    );
    if (!emit.isDone) emit(ChatState.loaded([...state.messages, tempMessage]));

    final result = await _sendMessageUseCase(SendMessageParams(
      peerId: event.peerId,
      content: event.content,
    ));

    result.fold(
      (failure) {
        if (!emit.isDone) {
          final withoutFailed = state.messages.where((m) => !m.id.startsWith('temp_')).toList();
          emit(ChatState.loaded(withoutFailed));
          emit(ChatState.error(ErrorFormatter.format(failure.message)));
        }
      },
      (savedEntity) {
        final base64Content = base64Encode(utf8.encode(event.content));
        _signaling.sendChatMessage(event.peerId, base64Content);
        final savedMessage = _entityToChatMessage(savedEntity);
        final updated = state.messages.map((m) => m.id == tempMessage.id ? savedMessage : m).toList();
        if (!emit.isDone) emit(ChatState.loaded(updated));
        _onMessageSent?.call(event.peerId, event.content, timestamp);
      },
    );
  }

  Future<void> _onVoiceMessageSendRequested(
    ChatVoiceMessageSendRequested event,
    Emitter<ChatState> emit,
  ) async {
    final timestamp = DateTime.now();
    final tempId = 'temp_${timestamp.millisecondsSinceEpoch}';
    final tempMessage = ChatMessage(
      id: tempId,
      senderId: _currentUserId ?? 'me',
      content: '',
      timestamp: timestamp,
      isMe: true,
      messageType: MessageType.voice,
      mediaFileId: null,
    );
    if (!emit.isDone) emit(ChatState.loaded([...state.messages, tempMessage]));

    final result = await _sendVoiceMessageUseCase(SendVoiceMessageParams(
      peerId: event.peerId,
      filePath: event.filePath,
    ));

    result.fold(
      (failure) {
        if (!emit.isDone) {
          final withoutFailed = state.messages.where((m) => !m.id.startsWith('temp_')).toList();
          emit(ChatState.loaded(withoutFailed));
          emit(ChatState.error(ErrorFormatter.format(failure.message)));
        }
      },
      (savedEntity) {
        _signaling.sendChatMessage(
          event.peerId,
          '',
          additionalPayload: {
            'media_file_id': savedEntity.mediaFileId,
            'message_type': 'voice',
          },
        );
        final savedMessage = _entityToChatMessage(savedEntity);
        final updated = state.messages.map((m) => m.id == tempId ? savedMessage : m).toList();
        if (!emit.isDone) emit(ChatState.loaded(updated));
        _onMessageSent?.call(event.peerId, 'Voice message', timestamp);
      },
    );
  }

  void _onScrollToBottomRequested(
    ChatScrollToBottomRequested event,
    Emitter<ChatState> emit,
  ) {
    emit(state);
  }

  void _onMessageReceived(
    ChatMessageReceived event,
    Emitter<ChatState> emit,
  ) {
    if (_currentPeerId != null && event.from != _currentPeerId) return;
    final isMe = _currentUserId != null && event.from == _currentUserId;
    if (isMe) return;
    final messageTimestamp = DateTime.fromMillisecondsSinceEpoch(event.timestamp * 1000);
    final messageId = 'ws_${event.timestamp}_${event.from}';
    if (state.messages.any((m) => m.id == messageId)) return;
    final msgType = MessageTypeX.fromString(event.messageType);
    final duplicateExists = state.messages.any((m) {
      if (m.senderId != event.from) return false;
      if (msgType == MessageType.voice && event.mediaFileId != null) {
        return m.mediaFileId == event.mediaFileId;
      }
      if (m.content != event.content) return false;
      return m.timestamp.difference(messageTimestamp).inSeconds.abs() < 5;
    });
    if (duplicateExists) return;
    final message = ChatMessage(
      id: messageId,
      senderId: event.from,
      content: event.content,
      timestamp: messageTimestamp,
      isMe: false,
      isDelivered: true,
      messageType: msgType,
      mediaFileId: event.mediaFileId,
    );
    emit(ChatState.loaded([...state.messages, message]));
  }

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    return super.close();
  }
}
