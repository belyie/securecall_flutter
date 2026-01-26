import 'package:dartz/dartz.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../repositories/contact_repository.dart';

/// Parameters for remove contact use case
class RemoveContactParams {
  final String userId;

  RemoveContactParams(this.userId);
}

/// Remove contact use case
class RemoveContactUseCase implements UseCase<void, RemoveContactParams> {
  final ContactRepository _repository;

  RemoveContactUseCase(this._repository);

  @override
  Future<Either<Failure, void>> call(RemoveContactParams params) {
    return _repository.removeContact(params.userId);
  }
}
