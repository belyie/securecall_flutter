import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/conversation_entity.dart';
import '../../repositories/message_repository.dart';

/// Use case: load conversation list for the current user
class GetConversationListUseCase implements UseCase<List<ConversationEntity>, GetConversationListParams> {
  final MessageRepository _repository;

  GetConversationListUseCase(this._repository);

  @override
  Future<Either<Failure, List<ConversationEntity>>> call(GetConversationListParams params) {
    return _repository.getConversationList(limit: params.limit);
  }
}

class GetConversationListParams extends Equatable {
  final int limit;

  const GetConversationListParams({this.limit = 20});

  @override
  List<Object?> get props => [limit];
}
