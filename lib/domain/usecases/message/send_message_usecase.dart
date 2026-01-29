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
    );
  }
}

class SendMessageParams extends Equatable {
  final String peerId;
  final String content;

  const SendMessageParams({
    required this.peerId,
    required this.content,
  });

  @override
  List<Object?> get props => [peerId, content];
}
