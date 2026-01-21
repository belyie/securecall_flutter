import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../error/failures.dart';

/// Base use case interface following Clean Architecture
/// [T] is the return type of the use case
/// [P] is the input parameters
abstract class UseCase<T, P> {
  Future<Either<Failure, T>> call(P params);
}

/// Use case without parameters
abstract class UseCaseNoParams<T> {
  Future<Either<Failure, T>> call();
}

/// Stream use case for real-time data
abstract class StreamUseCase<T, P> {
  Stream<Either<Failure, T>> call(P params);
}

/// No parameters class
class NoParams extends Equatable {
  const NoParams();
  
  @override
  List<Object?> get props => [];
}
