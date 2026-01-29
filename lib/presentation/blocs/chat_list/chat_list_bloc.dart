import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../core/utils/logger.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../../domain/usecases/message/get_conversation_list_usecase.dart';
import 'chat_list_event.dart';
import 'chat_list_state.dart';

/// BLoC for chat list - depends only on use case and signaling (SRP, DIP)
class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  final GetConversationListUseCase _getConversationListUseCase;
  final SignalingClient _signaling;
  StreamSubscription? _signalingSubscription;

  ChatListBloc({
    required GetConversationListUseCase getConversationListUseCase,
    required SignalingClient signaling,
  })  : _getConversationListUseCase = getConversationListUseCase,
        _signaling = signaling,
        super(const ChatListState.initial()) {
    on<ChatListLoadRequested>(_onLoadRequested);
    on<ChatListRefreshRequested>(_onRefreshRequested);
    on<ChatListMessageReceived>(_onMessageReceived);
    on<ChatListMessageSent>(_onMessageSent);
    on<ChatListConversationRead>(_onConversationRead);
    on<ChatListConversationUpdated>(_onConversationUpdated);

    _initSignaling();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      // Prioritize conversation_updated over chatMessage (more efficient)
      if (message.type == SignalingMessageType.conversationUpdated) {
        // Backend sends full conversation model - update list without API call
        final payload = message.payload;
        if (payload is Map<String, dynamic>) {
          try {
            final conversation = _parseConversationFromPayload(payload);
            if (conversation != null) {
              add(ChatListConversationUpdated(conversation: conversation));
            }
          } catch (e) {
            AppLogger.error('Failed to parse conversation_updated payload', e);
          }
        }
      } else if (message.type == SignalingMessageType.chatMessage) {
        // Fallback: if conversation_updated is not received, update manually
        // This is less efficient but provides backward compatibility
        final from = message.from;
        final base64Content = (message.payload as Map<String, dynamic>?)?['content'] as String?;

        if (from != null && base64Content != null) {
          final decodedContent = _decodeBase64Content(base64Content);

          add(ChatListMessageReceived(
            conversationId: from,
            peerId: from,
            message: decodedContent,
            timestamp: DateTime.fromMillisecondsSinceEpoch(message.timestamp * 1000),
          ));
        }
      } else if (message.type == SignalingMessageType.conversationCreated) {
        // Backend notifies new dialog (e.g. someone messaged you). Refresh list.
        add(const ChatListRefreshRequested());
      }
    });
  }

  /// Parse ConversationEntity from WebSocket payload
  ConversationEntity? _parseConversationFromPayload(Map<String, dynamic> json) {
    try {
      // Decode base64-encoded last message if present
      String? lastMessage;
      if (json['last_message'] is String) {
        lastMessage = _decodeBase64Content(json['last_message'] as String);
      }

      // Parse timestamps
      DateTime? lastMessageAt;
      if (json['last_message_at'] != null) {
        if (json['last_message_at'] is String) {
          lastMessageAt = DateTime.parse(json['last_message_at'] as String);
        } else if (json['last_message_at'] is int) {
          lastMessageAt = DateTime.fromMillisecondsSinceEpoch((json['last_message_at'] as int) * 1000);
        }
      }

      DateTime createdAt;
      if (json['created_at'] is String) {
        createdAt = DateTime.parse(json['created_at'] as String);
      } else if (json['created_at'] is int) {
        createdAt = DateTime.fromMillisecondsSinceEpoch((json['created_at'] as int) * 1000);
      } else {
        createdAt = DateTime.now();
      }

      DateTime updatedAt;
      if (json['updated_at'] is String) {
        updatedAt = DateTime.parse(json['updated_at'] as String);
      } else if (json['updated_at'] is int) {
        updatedAt = DateTime.fromMillisecondsSinceEpoch((json['updated_at'] as int) * 1000);
      } else {
        updatedAt = DateTime.now();
      }

      return ConversationEntity(
        id: json['id'] as String? ?? '',
        type: json['type'] as String? ?? 'private',
        name: json['name'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        peerId: json['peer_id'] as String?,
        peerName: json['peer_name'] as String?,
        peerUsername: json['peer_username'] as String?,
        lastMessage: lastMessage,
        lastMessageAt: lastMessageAt,
        unreadCount: (json['unread_count'] as int?) ?? 0,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    } catch (e) {
      AppLogger.error('Failed to parse conversation from payload', e);
      return null;
    }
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
      AppLogger.warning('Failed to decode base64 content in ChatListBloc, using as-is: $e');
      return base64Content;
    }
  }

  Future<void> _onLoadRequested(
    ChatListLoadRequested event,
    Emitter<ChatListState> emit,
  ) async {
    emit(const ChatListState.loading());
    final result = await _getConversationListUseCase(const GetConversationListParams(limit: 20));
    result.fold(
      (failure) {
        if (!emit.isDone) {
          AppLogger.error('Failed to load chat list', failure);
          emit(ChatListState.error(ErrorFormatter.format(failure.message)));
        }
      },
      (conversations) {
        if (!emit.isDone) emit(ChatListState.loaded(conversations));
      },
    );
  }

  Future<void> _onRefreshRequested(
    ChatListRefreshRequested event,
    Emitter<ChatListState> emit,
  ) async {
    final result = await _getConversationListUseCase(const GetConversationListParams(limit: 20));
    result.fold(
      (failure) {
        AppLogger.error('Failed to refresh chat list', failure);
        if (!emit.isDone) emit(ChatListState.loaded(state.conversations));
      },
      (conversations) {
        if (!emit.isDone) emit(ChatListState.loaded(conversations));
      },
    );
  }

  void _onMessageReceived(
    ChatListMessageReceived event,
    Emitter<ChatListState> emit,
  ) {
    final conversations = List<ConversationEntity>.from(state.conversations);
    
    // Find existing conversation or create new one
    final index = conversations.indexWhere(
      (c) => c.peerId == event.peerId || c.id == event.conversationId,
    );

    if (index >= 0) {
      // Update existing conversation
      final existing = conversations[index];
      conversations[index] = ConversationEntity(
        id: existing.id,
        type: existing.type,
        name: existing.name,
        avatarUrl: existing.avatarUrl,
        peerId: existing.peerId,
        peerName: existing.peerName,
        peerUsername: existing.peerUsername,
        lastMessage: event.message,
        lastMessageAt: event.timestamp,
        unreadCount: existing.unreadCount + 1,
        createdAt: existing.createdAt,
        updatedAt: event.timestamp,
      );
      
      // Move to top
      final updated = conversations.removeAt(index);
      conversations.insert(0, updated);
    } else {
      // Create new conversation (will be properly loaded from server on next refresh)
      // For now, just refresh the list
      add(const ChatListRefreshRequested());
      return;
    }

    emit(ChatListState.loaded(conversations));
  }

  void _onMessageSent(
    ChatListMessageSent event,
    Emitter<ChatListState> emit,
  ) {
    final conversations = List<ConversationEntity>.from(state.conversations);
    
    // Find existing conversation
    final index = conversations.indexWhere((c) => c.peerId == event.peerId);

    if (index >= 0) {
      // Update existing conversation
      final existing = conversations[index];
      conversations[index] = ConversationEntity(
        id: existing.id,
        type: existing.type,
        name: existing.name,
        avatarUrl: existing.avatarUrl,
        peerId: existing.peerId,
        peerName: existing.peerName,
        peerUsername: existing.peerUsername,
        lastMessage: event.message,
        lastMessageAt: event.timestamp,
        unreadCount: existing.unreadCount,
        createdAt: existing.createdAt,
        updatedAt: event.timestamp,
      );
      
      // Move to top
      final updated = conversations.removeAt(index);
      conversations.insert(0, updated);
    } else {
      // New conversation - refresh to get full data from server
      add(const ChatListRefreshRequested());
      return;
    }

    emit(ChatListState.loaded(conversations));
  }

  void _onConversationRead(
    ChatListConversationRead event,
    Emitter<ChatListState> emit,
  ) {
    final conversations = List<ConversationEntity>.from(state.conversations);
    // Match by conversation id or by peer_id (when opening chat by peer)
    final index = conversations.indexWhere(
      (c) => c.id == event.conversationId || c.peerId == event.conversationId,
    );

    if (index >= 0) {
      final existing = conversations[index];
      conversations[index] = ConversationEntity(
        id: existing.id,
        type: existing.type,
        name: existing.name,
        avatarUrl: existing.avatarUrl,
        peerId: existing.peerId,
        peerName: existing.peerName,
        peerUsername: existing.peerUsername,
        lastMessage: existing.lastMessage,
        lastMessageAt: existing.lastMessageAt,
        unreadCount: 0,
        createdAt: existing.createdAt,
        updatedAt: existing.updatedAt,
      );
    }

    emit(ChatListState.loaded(conversations));
  }

  void _onConversationUpdated(
    ChatListConversationUpdated event,
    Emitter<ChatListState> emit,
  ) {
    final conversations = List<ConversationEntity>.from(state.conversations);
    
    // Find existing conversation by id or peer_id
    final index = conversations.indexWhere(
      (c) => c.id == event.conversation.id || 
             (c.peerId != null && event.conversation.peerId != null && 
              c.peerId == event.conversation.peerId),
    );

    if (index >= 0) {
      // Update existing conversation
      conversations[index] = event.conversation;
      
      // Move to top
      final updated = conversations.removeAt(index);
      conversations.insert(0, updated);
    } else {
      // New conversation - add to top
      conversations.insert(0, event.conversation);
    }

    emit(ChatListState.loaded(conversations));
  }

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    return super.close();
  }
}
