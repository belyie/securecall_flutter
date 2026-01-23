import 'package:equatable/equatable.dart';
import '../../../domain/entities/conversation_entity.dart';

/// Status of chat list loading
enum ChatListStatus {
  initial,
  loading,
  loaded,
  error,
}

/// Chat list state
class ChatListState extends Equatable {
  final ChatListStatus status;
  final List<ConversationEntity> conversations;
  final String? errorMessage;

  const ChatListState({
    required this.status,
    required this.conversations,
    this.errorMessage,
  });

  const ChatListState.initial()
      : status = ChatListStatus.initial,
        conversations = const [],
        errorMessage = null;

  const ChatListState.loading()
      : status = ChatListStatus.loading,
        conversations = const [],
        errorMessage = null;

  const ChatListState.loaded(List<ConversationEntity> conversations)
      : status = ChatListStatus.loaded,
        conversations = conversations,
        errorMessage = null;

  const ChatListState.error(String message)
      : status = ChatListStatus.error,
        conversations = const [],
        errorMessage = message;

  ChatListState copyWith({
    ChatListStatus? status,
    List<ConversationEntity>? conversations,
    String? errorMessage,
  }) {
    return ChatListState(
      status: status ?? this.status,
      conversations: conversations ?? this.conversations,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, conversations, errorMessage];
}
