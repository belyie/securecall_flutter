import 'dart:convert';

import 'package:dartz/dartz.dart';
import '../../core/error/exceptions.dart';
import '../../core/error/failures.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/conversation_entity.dart';
import '../../domain/entities/message_entity.dart';
import '../../domain/entities/message_type.dart';
import '../../domain/repositories/message_repository.dart';
import '../datasources/remote/message_remote_datasource.dart';

/// Message repository implementation - maps datasource to domain (SRP, DIP)
class MessageRepositoryImpl implements MessageRepository {
  final MessageRemoteDataSource _remoteDataSource;

  MessageRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<MessageEntity>>> getMessages({
    required String peerId,
    int limit = 50,
    DateTime? before,
  }) async {
    try {
      final beforeTs = before != null ? before.millisecondsSinceEpoch ~/ 1000 : null;
      final list = await _remoteDataSource.getMessages(peerId, limit: limit, before: beforeTs);
      final entities = list.map(_mapToMessageEntity).toList();
      return Right(entities);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  MessageEntity _mapToMessageEntity(Map<String, dynamic> json) {
    final senderId = json['sender_id'] as String? ?? json['senderId'] as String? ?? '';
    final recipientId = json['receiver_id'] as String? ?? json['recipient_id'] as String? ?? '';
    final createdAt = json['created_at'];
    final timestamp = createdAt is String
        ? DateTime.parse(createdAt)
        : DateTime.fromMillisecondsSinceEpoch((createdAt as int?) ?? 0);
    final rawContent = json['content'] as String? ?? '';
    final content = _decodeContent(rawContent);
    final messageType = MessageTypeX.fromString(json['message_type'] as String?);
    final mediaFileId = json['media_file_id'] as String?;
    return MessageEntity(
      id: json['id']?.toString() ?? '',
      senderId: senderId,
      recipientId: recipientId,
      content: content,
      timestamp: timestamp,
      isDelivered: json['delivered'] as bool? ?? true,
      isRead: json['read'] as bool? ?? false,
      messageType: messageType,
      mediaFileId: mediaFileId,
    );
  }

  static String _decodeContent(String raw) {
    if (raw.isEmpty) return raw;
    try {
      return utf8.decode(base64Decode(raw));
    } catch (_) {
      return raw;
    }
  }

  @override
  Future<Either<Failure, MessageEntity>> sendMessage({
    required String peerId,
    required String content,
    String? mediaFileId,
    String? messageType,
  }) async {
    try {
      final json = await _remoteDataSource.sendMessage(
        peerId,
        content,
        mediaFileId: mediaFileId,
        messageType: messageType,
      );
      return Right(_mapToMessageEntity(json));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markConversationAsRead(String peerId) async {
    try {
      await _remoteDataSource.markConversationAsRead(peerId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ConversationEntity>>> getConversationList({
    int limit = 20,
  }) async {
    try {
      final list = await _remoteDataSource.getConversationList(limit: limit);
      return Right(list);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<CallEntity>>> getCallHistory({
    int limit = 50,
  }) async {
    try {
      final list = await _remoteDataSource.getCallHistory(limit: limit);
      final entities = list.map(_mapToCallEntity).toList();
      return Right(entities);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  CallEntity _mapToCallEntity(Map<String, dynamic> json) {
    DateTime? parseTime(dynamic v) {
      if (v == null) return null;
      if (v is String) return DateTime.tryParse(v);
      if (v is int) return DateTime.fromMillisecondsSinceEpoch(v * 1000);
      return null;
    }

    final createdAt = json['created_at'];
    final created = createdAt is String
        ? DateTime.parse(createdAt)
        : DateTime.fromMillisecondsSinceEpoch((createdAt as int?) ?? 0);

    return CallEntity(
      id: json['id']?.toString() ?? '',
      callerId: json['caller_id'] as String? ?? '',
      calleeId: json['callee_id'] as String? ?? '',
      callType: json['call_type'] as String? ?? 'video',
      status: json['status'] as String? ?? 'ended',
      endReason: json['end_reason'] as String?,
      startedAt: parseTime(json['started_at']),
      endedAt: parseTime(json['ended_at']),
      duration: json['duration'] as int? ?? 0,
      createdAt: created,
    );
  }
}
