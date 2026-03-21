import '../../../domain/entities/message_type.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String content;
  final DateTime timestamp;
  final bool isMe;
  final bool isDelivered;
  final bool isRead;
  final MessageType messageType;
  final String? mediaFileId;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.timestamp,
    required this.isMe,
    this.isDelivered = false,
    this.isRead = false,
    this.messageType = MessageType.text,
    this.mediaFileId,
  });

  bool get isVoice => messageType == MessageType.voice;

  ChatMessage copyWith({
    String? id,
    String? senderId,
    String? content,
    DateTime? timestamp,
    bool? isMe,
    bool? isDelivered,
    bool? isRead,
    MessageType? messageType,
    String? mediaFileId,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      isMe: isMe ?? this.isMe,
      isDelivered: isDelivered ?? this.isDelivered,
      isRead: isRead ?? this.isRead,
      messageType: messageType ?? this.messageType,
      mediaFileId: mediaFileId ?? this.mediaFileId,
    );
  }
}
