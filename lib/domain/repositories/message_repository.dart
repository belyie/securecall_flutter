import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';
import '../entities/call_entity.dart';
import '../entities/conversation_entity.dart';
import '../entities/message_entity.dart';

/// Message repository interface - domain layer contract (DIP)
abstract class MessageRepository {
  /// Get messages for a conversation with a peer
  Future<Either<Failure, List<MessageEntity>>> getMessages({
    required String peerId,
    int limit = 50,
    DateTime? before,
  });

  /// Send a message to a peer
  Future<Either<Failure, MessageEntity>> sendMessage({
    required String peerId,
    required String content,
    String? mediaFileId,
    String? messageType,
  });

  /// Mark all messages from a peer as read
  Future<Either<Failure, void>> markConversationAsRead(String peerId);

  /// Get conversation list for the current user
  Future<Either<Failure, List<ConversationEntity>>> getConversationList({
    int limit = 20,
  });

  /// Get call history for the current user
  Future<Either<Failure, List<CallEntity>>> getCallHistory({
    int limit = 50,
  });
}
