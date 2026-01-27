import 'package:equatable/equatable.dart';

import '../../../domain/entities/contact_entity.dart';

/// Events for contacts BLoC
abstract class ContactsEvent extends Equatable {
  const ContactsEvent();

  @override
  List<Object?> get props => [];
}

/// Load contacts event
class ContactsLoadRequested extends ContactsEvent {
  const ContactsLoadRequested();
}

/// Add contact event
class ContactAddRequested extends ContactsEvent {
  final String userId;

  const ContactAddRequested(this.userId);

  @override
  List<Object?> get props => [userId];
}

/// Remove contact event
class ContactRemoveRequested extends ContactsEvent {
  final String userId;

  const ContactRemoveRequested(this.userId);

  @override
  List<Object?> get props => [userId];
}

/// Refresh contacts event
class ContactsRefreshRequested extends ContactsEvent {
  const ContactsRefreshRequested();
}

/// Event when contact is updated via WebSocket (full contact model)
class ContactUpdatedReceived extends ContactsEvent {
  final ContactEntity contact;

  const ContactUpdatedReceived({
    required this.contact,
  });

  @override
  List<Object?> get props => [contact];
}
