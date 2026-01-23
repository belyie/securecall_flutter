import 'package:equatable/equatable.dart';

/// Events for Chat BLoC
abstract class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object?> get props => [];
}

/// Load messages for a conversation
class ChatMessagesLoadRequested extends ChatEvent {
  final String peerId;

  const ChatMessagesLoadRequested({required this.peerId});

  @override
  List<Object?> get props => [peerId];
}

/// Send a message
class ChatMessageSendRequested extends ChatEvent {
  final String peerId;
  final String content;

  const ChatMessageSendRequested({
    required this.peerId,
    required this.content,
  });

  @override
  List<Object?> get props => [peerId, content];
}

/// Incoming message received
class ChatMessageReceived extends ChatEvent {
  final String from;
  final String content;
  final int timestamp;

  const ChatMessageReceived({
    required this.from,
    required this.content,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [from, content, timestamp];
}

/// Request to scroll to bottom
class ChatScrollToBottomRequested extends ChatEvent {
  const ChatScrollToBottomRequested();
}
