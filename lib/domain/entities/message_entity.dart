import 'package:equatable/equatable.dart';

/// Domain entity for a chat message (no presentation concerns like isMe)
class MessageEntity extends Equatable {
  final String id;
  final String senderId;
  final String recipientId;
  final String content;
  final DateTime timestamp;
  final bool isDelivered;
  final bool isRead;

  const MessageEntity({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.content,
    required this.timestamp,
    this.isDelivered = false,
    this.isRead = false,
  });

  @override
  List<Object?> get props => [id, senderId, recipientId, content, timestamp, isDelivered, isRead];
}
