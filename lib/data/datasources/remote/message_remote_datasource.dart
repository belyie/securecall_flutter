import 'dart:convert';
import '../../../core/error/exceptions.dart';
import '../../../domain/entities/conversation_entity.dart';
import 'dio_client.dart';

/// Message remote data source interface
abstract class MessageRemoteDataSource {
  Future<List<ConversationEntity>> getConversationList({int limit = 20});
  
  /// Get messages for a conversation with a peer
  Future<List<Map<String, dynamic>>> getMessages(String peerId, {int limit = 50, int? before});
  
  /// Send a message to a peer
  Future<Map<String, dynamic>> sendMessage(String peerId, String content);
}

/// Message remote data source implementation
class MessageRemoteDataSourceImpl implements MessageRemoteDataSource {
  final DioClient _dioClient;

  MessageRemoteDataSourceImpl(this._dioClient);

  @override
  Future<List<ConversationEntity>> getConversationList({int limit = 20}) async {
    try {
      final response = await _dioClient.get<Map<String, dynamic>>(
        '/api/v1/messages/conversations',
        queryParameters: {'limit': limit},
      );

      final conversationsData = response.data?['conversations'] as List<dynamic>?;
      if (conversationsData == null) {
        return [];
      }

      return conversationsData
          .map((json) => _ConversationModel.fromJson(json as Map<String, dynamic>).toEntity())
          .toList();
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getMessages(String peerId, {int limit = 50, int? before}) async {
    try {
      final queryParams = <String, dynamic>{
        'limit': limit,
        if (before != null) 'before': before,
      };
      
      final response = await _dioClient.get<Map<String, dynamic>>(
        '/api/v1/messages/$peerId',
        queryParameters: queryParams,
      );

      final messagesData = response.data?['messages'] as List<dynamic>?;
      if (messagesData == null) {
        return [];
      }

      return messagesData
          .map((json) => json as Map<String, dynamic>)
          .toList();
    } on ServerException catch (e) {
      // If 404 - chat doesn't exist yet, return empty list instead of error
      if (e.statusCode == 404) {
        return [];
      }
      rethrow;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<Map<String, dynamic>> sendMessage(String peerId, String content) async {
    try {
      // Encode content to base64 (server expects base64-encoded encrypted content)
      // For now, we encode plain text as base64. In production, content should be encrypted first.
      final base64Content = base64Encode(utf8.encode(content));
      
      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/messages',
        data: {
          'peer_id': peerId,
          'content': base64Content,
        },
      );

      if (response.data == null) {
        throw const ServerException(message: 'Response data is null');
      }

      return response.data!;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}

/// Internal model for conversation (matches server response)
class _ConversationModel {
  final String id;
  final String type;
  final String? name;
  final String? avatarUrl;
  final String? peerId;
  final String? peerName;
  final String? peerUsername;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  _ConversationModel({
    required this.id,
    required this.type,
    this.name,
    this.avatarUrl,
    this.peerId,
    this.peerName,
    this.peerUsername,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory _ConversationModel.fromJson(Map<String, dynamic> json) {
    return _ConversationModel(
      id: json['id'] as String,
      type: json['type'] as String? ?? 'private',
      name: json['name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      peerId: json['peer_id'] as String?,
      peerName: json['peer_name'] as String?,
      peerUsername: json['peer_username'] as String?,
      lastMessage: json['last_message'] as String?,
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'] as String)
          : null,
      unreadCount: (json['unread_count'] as int?) ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  ConversationEntity toEntity() {
    return ConversationEntity(
      id: id,
      type: type,
      name: name,
      avatarUrl: avatarUrl,
      peerId: peerId,
      peerName: peerName,
      peerUsername: peerUsername,
      lastMessage: lastMessage,
      lastMessageAt: lastMessageAt,
      unreadCount: unreadCount,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
