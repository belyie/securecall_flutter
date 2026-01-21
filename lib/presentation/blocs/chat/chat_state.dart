import 'package:equatable/equatable.dart';
import '../../../features/chat/chat_screen.dart';

/// States for Chat BLoC
class ChatState extends Equatable {
  final ChatStatus status;
  final List<ChatMessage> messages;
  final String? errorMessage;

  const ChatState({
    this.status = ChatStatus.initial,
    this.messages = const [],
    this.errorMessage,
  });

  const ChatState.initial() : this();

  const ChatState.loading() : this(status: ChatStatus.loading);

  const ChatState.loaded(List<ChatMessage> messages)
      : this(
          status: ChatStatus.loaded,
          messages: messages,
        );

  const ChatState.error(String message)
      : this(
          status: ChatStatus.error,
          errorMessage: message,
        );

  ChatState copyWith({
    ChatStatus? status,
    List<ChatMessage>? messages,
    String? errorMessage,
  }) {
    return ChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, messages, errorMessage];
}

enum ChatStatus {
  initial,
  loading,
  loaded,
  error,
}
