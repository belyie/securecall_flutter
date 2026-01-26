import 'package:dartz/dartz.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/contact_entity.dart';
import '../../repositories/contact_repository.dart';

/// Parameters for add contact use case
class AddContactParams {
  final String userId;

  AddContactParams(this.userId);
}

/// Add contact use case
class AddContactUseCase implements UseCase<ContactEntity, AddContactParams> {
  final ContactRepository _repository;

  AddContactUseCase(this._repository);

  @override
  Future<Either<Failure, ContactEntity>> call(AddContactParams params) {
    return _repository.addContact(params.userId);
  }
}
