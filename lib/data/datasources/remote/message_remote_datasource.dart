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
  Future<Map<String, dynamic>> sendMessage(
    String peerId,
    String content, {
    String? mediaFileId,
    String? messageType,
  });
  
  /// Mark all messages from a peer as read
  Future<void> markConversationAsRead(String peerId);

  /// Get call history for the current user
  Future<List<Map<String, dynamic>>> getCallHistory({int limit = 50});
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

      // Decode base64-encoded content in messages
      return messagesData.map((json) {
        final messageMap = Map<String, dynamic>.from(json as Map<String, dynamic>);
        if (messageMap['content'] is String) {
          try {
            final base64Content = messageMap['content'] as String;
            messageMap['content'] = utf8.decode(base64Decode(base64Content));
          } catch (e) {
            // If decoding fails, keep original content (might be plain text or invalid base64)
            // Log error but don't fail the entire request
          }
        }
        return messageMap;
      }).toList();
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
  Future<Map<String, dynamic>> sendMessage(
    String peerId,
    String content, {
    String? mediaFileId,
    String? messageType,
  }) async {
    try {
      final base64Content = base64Encode(utf8.encode(content));
      final data = <String, dynamic>{
        'peer_id': peerId,
        'content': base64Content,
        if (mediaFileId != null) 'media_file_id': mediaFileId,
        if (messageType != null) 'message_type': messageType,
      };

      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/messages',
        data: data,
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

  @override
  Future<void> markConversationAsRead(String peerId) async {
    try {
      await _dioClient.put<Map<String, dynamic>>(
        '/api/v1/messages/conversation/$peerId/read',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getCallHistory({int limit = 50}) async {
    try {
      final response = await _dioClient.get<Map<String, dynamic>>(
        '/api/v1/calls',
        queryParameters: {'limit': limit},
      );
      final callsData = response.data?['calls'] as List<dynamic>?;
      if (callsData == null) return [];
      return callsData
          .map((e) => Map<String, dynamic>.from(e as Map<String, dynamic>))
          .toList();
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
      lastMessage: _decodeBase64Content(json['last_message'] as String?),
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

  /// Decode base64-encoded content
  static String? _decodeBase64Content(String? content) {
    if (content == null || content.isEmpty) {
      return content;
    }
    try {
      return utf8.decode(base64Decode(content));
    } catch (e) {
      // If decoding fails, return original content (might be plain text or invalid base64)
      return content;
    }
  }
}
