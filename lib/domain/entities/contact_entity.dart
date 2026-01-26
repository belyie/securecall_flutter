import 'package:equatable/equatable.dart';
import 'user_entity.dart';

/// Contact entity - domain layer representation
/// Represents a user that has been added to contacts
class ContactEntity extends Equatable {
  final String id;
  final UserEntity user;
  final DateTime addedAt;

  const ContactEntity({
    required this.id,
    required this.user,
    required this.addedAt,
  });

  @override
  List<Object?> get props => [id, user, addedAt];
}
