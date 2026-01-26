import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';
import '../entities/contact_entity.dart';

/// Contact repository interface - domain layer contract
abstract class ContactRepository {
  /// Get all contacts
  Future<Either<Failure, List<ContactEntity>>> getContacts();

  /// Add a contact by user ID
  Future<Either<Failure, ContactEntity>> addContact(String userId);

  /// Remove a contact by user ID
  Future<Either<Failure, void>> removeContact(String userId);

  /// Check if a user is in contacts
  Future<Either<Failure, bool>> isContact(String userId);
}
