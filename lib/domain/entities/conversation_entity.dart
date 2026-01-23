import 'package:equatable/equatable.dart';

/// Conversation entity - represents a chat conversation
class ConversationEntity extends Equatable {
  final String id;
  final String type; // "private" or "group"
  final String? name;
  final String? avatarUrl;
  final String? peerId; // For private chats, the other user's ID
  final String? peerName; // For private chats, the other user's name
  final String? peerUsername; // For private chats, the other user's username
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ConversationEntity({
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

  /// Check if this is a private conversation
  bool get isPrivate => type == 'private';

  /// Get display name for the conversation
  String get displayName {
    if (isPrivate && peerName != null) {
      return peerName!;
    }
    return name ?? 'Unknown';
  }

  /// Get display avatar URL
  String? get displayAvatarUrl {
    if (isPrivate) {
      return avatarUrl;
    }
    return avatarUrl;
  }

  @override
  List<Object?> get props => [
        id,
        type,
        name,
        avatarUrl,
        peerId,
        peerName,
        peerUsername,
        lastMessage,
        lastMessageAt,
        unreadCount,
        createdAt,
        updatedAt,
      ];
}
