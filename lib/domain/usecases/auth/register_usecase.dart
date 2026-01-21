import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/user_entity.dart';
import '../../repositories/auth_repository.dart';

/// Register use case
class RegisterUseCase implements UseCase<AuthResultEntity, RegisterParams> {
  final AuthRepository _repository;

  RegisterUseCase(this._repository);

  @override
  Future<Either<Failure, AuthResultEntity>> call(RegisterParams params) {
    return _repository.register(
      username: params.username,
      password: params.password,
      name: params.name,
      photoUrl: params.photoUrl,
    );
  }
}

/// Register parameters
class RegisterParams extends Equatable {
  final String username;
  final String password;
  final String name;
  final String? photoUrl;

  const RegisterParams({
    required this.username,
    required this.password,
    required this.name,
    this.photoUrl,
  });

  @override
  List<Object?> get props => [username, password, name, photoUrl];
}
