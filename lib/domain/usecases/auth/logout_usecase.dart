import 'package:dartz/dartz.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../repositories/auth_repository.dart';

/// Logout use case
class LogoutUseCase implements UseCaseNoParams<void> {
  final AuthRepository _repository;

  LogoutUseCase(this._repository);

  @override
  Future<Either<Failure, void>> call() {
    return _repository.logout();
  }
}
