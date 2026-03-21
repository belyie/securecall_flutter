import 'package:equatable/equatable.dart';
import 'message_type.dart';

class MessageEntity extends Equatable {
  final String id;
  final String senderId;
  final String recipientId;
  final String content;
  final DateTime timestamp;
  final bool isDelivered;
  final bool isRead;
  final MessageType messageType;
  final String? mediaFileId;

  const MessageEntity({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.content,
    required this.timestamp,
    this.isDelivered = false,
    this.isRead = false,
    this.messageType = MessageType.text,
    this.mediaFileId,
  });

  bool get isVoice => messageType == MessageType.voice;

  @override
  List<Object?> get props => [
        id,
        senderId,
        recipientId,
        content,
        timestamp,
        isDelivered,
        isRead,
        messageType,
        mediaFileId,
      ];
}

