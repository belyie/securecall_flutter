import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/logger.dart';
import '../../../data/datasources/remote/message_remote_datasource.dart';
import 'chat_message.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// Callback for when a message is sent (to update chat list)
typedef OnMessageSent = void Function(String peerId, String message, DateTime timestamp);

/// BLoC for managing chat state
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final SignalingClient _signaling;
  final MessageRemoteDataSource _messageDataSource;
  final OnMessageSent? _onMessageSent;
  final String? _currentUserId;
  StreamSubscription<SignalingMessage>? _signalingSubscription;
  String? _currentPeerId;

  ChatBloc({
    required SignalingClient signaling,
    required MessageRemoteDataSource messageDataSource,
    OnMessageSent? onMessageSent,
    String? currentUserId,
  })  : _signaling = signaling,
        _messageDataSource = messageDataSource,
        _onMessageSent = onMessageSent,
        _currentUserId = currentUserId,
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
        final base64Content = (message.payload as Map<String, dynamic>?)?['content'] as String? ?? '';
        final decodedContent = _decodeBase64Content(base64Content);
        
        add(ChatMessageReceived(
          from: message.from ?? 'unknown',
          content: decodedContent,
          timestamp: message.timestamp,
        ));
      }
    });
  }

  /// Decode base64-encoded content
  String _decodeBase64Content(String base64Content) {
    if (base64Content.isEmpty) {
      return base64Content;
    }
    try {
      return utf8.decode(base64Decode(base64Content));
    } catch (e) {
      // If decoding fails, return original content (might be plain text or invalid base64)
      AppLogger.warning('Failed to decode base64 content, using as-is: $e');
      return base64Content;
    }
  }

  Future<void> _onMessagesLoadRequested(
    ChatMessagesLoadRequested event,
    Emitter<ChatState> emit,
  ) async {
    // If loading older messages (lazy loading), keep current state
    final isLazyLoading = event.before != null;
    
    if (!isLazyLoading) {
      _currentPeerId = event.peerId;
      emit(const ChatState.loading());
    }

    try {
      // Convert before DateTime to Unix timestamp for API
      int? beforeTimestamp;
      if (event.before != null) {
        beforeTimestamp = event.before!.millisecondsSinceEpoch ~/ 1000;
      }
      
      // Load messages from server (server returns DESC - newest first)
      final messagesData = await _messageDataSource.getMessages(
        event.peerId,
        limit: 50,
        before: beforeTimestamp,
      );
      
      // Convert to ChatMessage list
      final newMessages = messagesData.map((json) {
        final senderId = json['sender_id'] as String? ?? json['senderId'] as String? ?? '';
        final isMe = _currentUserId != null && senderId == _currentUserId;
        
        return ChatMessage(
          id: json['id']?.toString() ?? json['id'].toString(),
          senderId: senderId,
          content: json['content'] as String? ?? '',
          timestamp: json['created_at'] is String
              ? DateTime.parse(json['created_at'] as String)
              : DateTime.fromMillisecondsSinceEpoch(
                  (json['created_at'] as int?) ?? 
                  (json['timestamp'] as int?) ?? 
                  DateTime.now().millisecondsSinceEpoch),
          isMe: isMe,
          isDelivered: json['delivered'] as bool? ?? true,
          isRead: json['read'] as bool? ?? false,
        );
      }).toList();
      
      // Server returns messages DESC (newest first), but for chat UI we need:
      // - Newest messages at the bottom (for initial load)
      // - Older messages at the top (for lazy loading)
      
      List<ChatMessage> finalMessages;
      if (isLazyLoading) {
        // Lazy loading: prepend older messages to existing list
        // Server returns DESC, so we reverse to get oldest first, then prepend
        final reversed = newMessages.reversed.toList();
        finalMessages = [...reversed, ...state.messages];
      } else {
        // Initial load: reverse to get oldest first (newest at bottom)
        finalMessages = newMessages.reversed.toList();
      }
      
      // Remove duplicates by ID
      final seenIds = <String>{};
      finalMessages = finalMessages.where((msg) {
        if (seenIds.contains(msg.id)) {
          return false;
        }
        seenIds.add(msg.id);
        return true;
      }).toList();
      
      emit(ChatState.loaded(finalMessages));
    } catch (e) {
      AppLogger.error('Failed to load messages', e);
      if (!isLazyLoading) {
        emit(ChatState.error('Не удалось загрузить сообщения: $e'));
      }
    }
  }

  Future<void> _onMessageSendRequested(
    ChatMessageSendRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final timestamp = DateTime.now();
      
      // Optimistic update
      final tempMessage = ChatMessage(
        id: 'temp_${timestamp.millisecondsSinceEpoch}',
        senderId: _currentUserId ?? 'me',
        content: event.content,
        timestamp: timestamp,
        isMe: true,
      );

      emit(ChatState.loaded([...state.messages, tempMessage]));

      // Send via API first (to save on server)
      Map<String, dynamic>? savedMessage;
      try {
        savedMessage = await _messageDataSource.sendMessage(event.peerId, event.content);
        AppLogger.debug('Message saved to server: ${savedMessage['id']}');
      } catch (e) {
        AppLogger.warning('Failed to save message to server, but will send via WebSocket: $e');
      }

      // Also send via signaling (WebSocket) for real-time delivery
      // Encode content to base64 before sending via WebSocket
      final base64Content = base64Encode(utf8.encode(event.content));
      _signaling.sendChatMessage(event.peerId, base64Content);

      // Update message with server response if available
      if (savedMessage != null) {
        final savedId = savedMessage['id']?.toString() ?? savedMessage['id'].toString();
        final savedTimestamp = savedMessage['created_at'] is String
            ? DateTime.parse(savedMessage['created_at'] as String)
            : timestamp;
        
        // Decode content from server response if it's base64
        String savedContent = event.content; // Use original content by default
        if (savedMessage['content'] is String) {
          try {
            savedContent = _decodeBase64Content(savedMessage['content'] as String);
          } catch (e) {
            // If decoding fails, use original content
            AppLogger.warning('Failed to decode saved message content, using original: $e');
          }
        }
        
        // Replace temp message with saved one
        final updatedMessages = state.messages.map((msg) {
          if (msg.id == tempMessage.id) {
            return ChatMessage(
              id: savedId,
              senderId: msg.senderId,
              content: savedContent,
              timestamp: savedTimestamp,
              isMe: msg.isMe,
              isDelivered: true,
            );
          }
          return msg;
        }).toList();
        
        emit(ChatState.loaded(updatedMessages));
      }

      // Notify chat list about sent message
      _onMessageSent?.call(event.peerId, event.content, timestamp);
    } catch (e) {
      AppLogger.error('Failed to send message', e);
      // Remove optimistic message on error
      final messagesWithoutFailed = state.messages
          .where((msg) => !msg.id.startsWith('temp_'))
          .toList();
      emit(ChatState.loaded(messagesWithoutFailed));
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

    final isMe = _currentUserId != null && event.from == _currentUserId;
    
    // Don't add own messages received via WebSocket - they're already in the list
    // (either as optimistic updates or from API response)
    if (isMe) {
      return;
    }

    final messageTimestamp = DateTime.fromMillisecondsSinceEpoch(event.timestamp * 1000);
    
    // Check if message already exists (avoid duplicates)
    // Check by ID first
    final messageId = 'ws_${event.timestamp}_${event.from}';
    if (state.messages.any((msg) => msg.id == messageId)) {
      return;
    }
    
    // Also check by content and timestamp (within 5 seconds) to catch duplicates
    // with different IDs (e.g., from different sources)
    final duplicateExists = state.messages.any((msg) {
      if (msg.senderId != event.from || msg.content != event.content) {
        return false;
      }
      final timeDiff = (msg.timestamp.difference(messageTimestamp).inSeconds).abs();
      return timeDiff < 5; // Same message within 5 seconds
    });
    
    if (duplicateExists) {
      return;
    }
    
    final message = ChatMessage(
      id: messageId,
      senderId: event.from,
      content: event.content,
      timestamp: messageTimestamp,
      isMe: isMe,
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
