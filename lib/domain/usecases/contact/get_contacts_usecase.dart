import 'package:dartz/dartz.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/contact_entity.dart';
import '../../repositories/contact_repository.dart';

/// Get contacts use case
class GetContactsUseCase implements UseCaseNoParams<List<ContactEntity>> {
  final ContactRepository _repository;

  GetContactsUseCase(this._repository);

  @override
  Future<Either<Failure, List<ContactEntity>>> call() {
    return _repository.getContacts();
  }
}
