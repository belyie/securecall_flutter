import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/message_entity.dart';
import '../../repositories/message_repository.dart';

/// Use case: send a message to a peer
class SendMessageUseCase implements UseCase<MessageEntity, SendMessageParams> {
  final MessageRepository _repository;

  SendMessageUseCase(this._repository);

  @override
  Future<Either<Failure, MessageEntity>> call(SendMessageParams params) {
    return _repository.sendMessage(
      peerId: params.peerId,
      content: params.content,
      mediaFileId: params.mediaFileId,
      messageType: params.messageType,
    );
  }
}

class SendMessageParams extends Equatable {
  final String peerId;
  final String content;
  final String? mediaFileId;
  final String? messageType;

  const SendMessageParams({
    required this.peerId,
    required this.content,
    this.mediaFileId,
    this.messageType,
  });

  @override
  List<Object?> get props => [peerId, content, mediaFileId, messageType];
}
