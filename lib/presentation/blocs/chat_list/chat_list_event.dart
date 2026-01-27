import 'package:equatable/equatable.dart';

import '../../../domain/entities/conversation_entity.dart';

/// Base class for chat list events
abstract class ChatListEvent extends Equatable {
  const ChatListEvent();

  @override
  List<Object?> get props => [];
}

/// Event to load the chat list
class ChatListLoadRequested extends ChatListEvent {
  const ChatListLoadRequested();
}

/// Event to refresh the chat list
class ChatListRefreshRequested extends ChatListEvent {
  const ChatListRefreshRequested();
}

/// Event when a new message is received (updates chat list)
class ChatListMessageReceived extends ChatListEvent {
  final String conversationId;
  final String peerId;
  final String message;
  final DateTime timestamp;

  const ChatListMessageReceived({
    required this.conversationId,
    required this.peerId,
    required this.message,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [conversationId, peerId, message, timestamp];
}

/// Event when a message is sent (updates chat list)
class ChatListMessageSent extends ChatListEvent {
  final String peerId;
  final String message;
  final DateTime timestamp;

  const ChatListMessageSent({
    required this.peerId,
    required this.message,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [peerId, message, timestamp];
}

/// Event to mark conversation as read
class ChatListConversationRead extends ChatListEvent {
  final String conversationId;

  const ChatListConversationRead({
    required this.conversationId,
  });

  @override
  List<Object?> get props => [conversationId];
}

/// Event when conversation is updated via WebSocket (full conversation model)
class ChatListConversationUpdated extends ChatListEvent {
  final ConversationEntity conversation;

  const ChatListConversationUpdated({
    required this.conversation,
  });

  @override
  List<Object?> get props => [conversation];
}
