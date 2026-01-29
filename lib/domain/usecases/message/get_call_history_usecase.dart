import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/call_entity.dart';
import '../../repositories/message_repository.dart';

/// Use case: load call history for the current user
class GetCallHistoryUseCase implements UseCase<List<CallEntity>, GetCallHistoryParams> {
  final MessageRepository _repository;

  GetCallHistoryUseCase(this._repository);

  @override
  Future<Either<Failure, List<CallEntity>>> call(GetCallHistoryParams params) {
    return _repository.getCallHistory(limit: params.limit);
  }
}

class GetCallHistoryParams extends Equatable {
  final int limit;

  const GetCallHistoryParams({this.limit = 50});

  @override
  List<Object?> get props => [limit];
}
