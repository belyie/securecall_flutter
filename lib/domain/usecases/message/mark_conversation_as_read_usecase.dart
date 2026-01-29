import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../repositories/message_repository.dart';

/// Use case: mark all messages from a peer as read
class MarkConversationAsReadUseCase implements UseCase<void, MarkConversationAsReadParams> {
  final MessageRepository _repository;

  MarkConversationAsReadUseCase(this._repository);

  @override
  Future<Either<Failure, void>> call(MarkConversationAsReadParams params) {
    return _repository.markConversationAsRead(params.peerId);
  }
}

class MarkConversationAsReadParams extends Equatable {
  final String peerId;

  const MarkConversationAsReadParams({required this.peerId});

  @override
  List<Object?> get props => [peerId];
}
