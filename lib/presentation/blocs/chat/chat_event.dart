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
  final DateTime? before; // For lazy loading - load messages before this timestamp

  const ChatMessagesLoadRequested({
    required this.peerId,
    this.before,
  });

  @override
  List<Object?> get props => [peerId, before];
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

/// Send a voice message
class ChatVoiceMessageSendRequested extends ChatEvent {
  final String peerId;
  final String filePath;

  const ChatVoiceMessageSendRequested({
    required this.peerId,
    required this.filePath,
  });

  @override
  List<Object?> get props => [peerId, filePath];
}

/// Incoming message received
class ChatMessageReceived extends ChatEvent {
  final String from;
  final String content;
  final int timestamp;
  final String? mediaFileId;
  final String? messageType;

  const ChatMessageReceived({
    required this.from,
    required this.content,
    required this.timestamp,
    this.mediaFileId,
    this.messageType,
  });

  @override
  List<Object?> get props => [from, content, timestamp, mediaFileId, messageType];
}

/// Request to scroll to bottom
class ChatScrollToBottomRequested extends ChatEvent {
  const ChatScrollToBottomRequested();
}
