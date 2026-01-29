import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/message_entity.dart';
import '../../repositories/message_repository.dart';

/// Use case: load messages for a conversation
class GetMessagesUseCase implements UseCase<List<MessageEntity>, GetMessagesParams> {
  final MessageRepository _repository;

  GetMessagesUseCase(this._repository);

  @override
  Future<Either<Failure, List<MessageEntity>>> call(GetMessagesParams params) {
    return _repository.getMessages(
      peerId: params.peerId,
      limit: params.limit,
      before: params.before,
    );
  }
}

class GetMessagesParams extends Equatable {
  final String peerId;
  final int limit;
  final DateTime? before;

  const GetMessagesParams({
    required this.peerId,
    this.limit = 50,
    this.before,
  });

  @override
  List<Object?> get props => [peerId, limit, before];
}
