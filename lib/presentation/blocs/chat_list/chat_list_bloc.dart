import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/logger.dart';
import '../../../data/datasources/remote/message_remote_datasource.dart';
import '../../../domain/entities/conversation_entity.dart';
import 'chat_list_event.dart';
import 'chat_list_state.dart';

/// BLoC for managing chat list
class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  final MessageRemoteDataSource _messageDataSource;
  final SignalingClient _signaling;
  StreamSubscription? _signalingSubscription;

  ChatListBloc({
    required MessageRemoteDataSource messageDataSource,
    required SignalingClient signaling,
  })  : _messageDataSource = messageDataSource,
        _signaling = signaling,
        super(const ChatListState.initial()) {
    on<ChatListLoadRequested>(_onLoadRequested);
    on<ChatListRefreshRequested>(_onRefreshRequested);
    on<ChatListMessageReceived>(_onMessageReceived);
    on<ChatListMessageSent>(_onMessageSent);
    on<ChatListConversationRead>(_onConversationRead);

    _initSignaling();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      if (message.type == SignalingMessageType.chatMessage) {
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

    try {
      final conversations = await _messageDataSource.getConversationList();
      emit(ChatListState.loaded(conversations));
    } catch (e) {
      AppLogger.error('Failed to load chat list', e);
      emit(ChatListState.error('Не удалось загрузить список чатов: $e'));
    }
  }

  Future<void> _onRefreshRequested(
    ChatListRefreshRequested event,
    Emitter<ChatListState> emit,
  ) async {
    try {
      final conversations = await _messageDataSource.getConversationList();
      emit(ChatListState.loaded(conversations));
    } catch (e) {
      AppLogger.error('Failed to refresh chat list', e);
      // Don't emit error on refresh, just log it
    }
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
    final index = conversations.indexWhere((c) => c.id == event.conversationId);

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

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    return super.close();
  }
}
