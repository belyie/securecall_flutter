import 'package:equatable/equatable.dart';
import '../../../domain/entities/contact_entity.dart';

/// Status enum for contacts state
enum ContactsStatus {
  initial,
  loading,
  loaded,
  error,
  adding,
  removing,
}

/// State for contacts BLoC
class ContactsState extends Equatable {
  final ContactsStatus status;
  final List<ContactEntity> contacts;
  final String? errorMessage;

  const ContactsState({
    required this.status,
    required this.contacts,
    this.errorMessage,
  });

  /// Initial state
  const ContactsState.initial()
      : status = ContactsStatus.initial,
        contacts = const [],
        errorMessage = null;

  /// Loading state
  const ContactsState.loading()
      : status = ContactsStatus.loading,
        contacts = const [],
        errorMessage = null;

  /// Loaded state
  const ContactsState.loaded(this.contacts)
      : status = ContactsStatus.loaded,
        errorMessage = null;

  /// Error state
  const ContactsState.error(this.errorMessage)
      : status = ContactsStatus.error,
        contacts = const [];

  /// Adding contact state
  const ContactsState.adding(this.contacts)
      : status = ContactsStatus.adding,
        errorMessage = null;

  /// Removing contact state
  const ContactsState.removing(this.contacts)
      : status = ContactsStatus.removing,
        errorMessage = null;

  @override
  List<Object?> get props => [status, contacts, errorMessage];
}
