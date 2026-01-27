import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../core/utils/logger.dart';
import '../../../data/models/contact_model.dart';
import '../../../domain/entities/contact_entity.dart';
import '../../../domain/usecases/contact/add_contact_usecase.dart';
import '../../../domain/usecases/contact/get_contacts_usecase.dart';
import '../../../domain/usecases/contact/remove_contact_usecase.dart';
import 'contacts_event.dart';
import 'contacts_state.dart';

/// BLoC for managing contacts
class ContactsBloc extends Bloc<ContactsEvent, ContactsState> {
  final GetContactsUseCase _getContactsUseCase;
  final AddContactUseCase _addContactUseCase;
  final RemoveContactUseCase _removeContactUseCase;
  final SignalingClient _signaling;
  StreamSubscription<SignalingMessage>? _signalingSubscription;

  ContactsBloc({
    required GetContactsUseCase getContactsUseCase,
    required AddContactUseCase addContactUseCase,
    required RemoveContactUseCase removeContactUseCase,
    required SignalingClient signaling,
  })  : _getContactsUseCase = getContactsUseCase,
        _addContactUseCase = addContactUseCase,
        _removeContactUseCase = removeContactUseCase,
        _signaling = signaling,
        super(const ContactsState.initial()) {
    on<ContactsLoadRequested>(_onLoadRequested);
    on<ContactAddRequested>(_onAddRequested);
    on<ContactRemoveRequested>(_onRemoveRequested);
    on<ContactsRefreshRequested>(_onRefreshRequested);
    on<ContactUpdatedReceived>(_onContactUpdated);
    _initSignaling();
  }

  void _initSignaling() {
    _signalingSubscription = _signaling.messages.listen((message) {
      // Prioritize contact_updated over contact_added (more efficient)
      if (message.type == SignalingMessageType.contactUpdated) {
        // Backend sends full contact model - update list without API call
        final payload = message.payload;
        if (payload is Map<String, dynamic>) {
          try {
            final contact = _parseContactFromPayload(payload);
            if (contact != null) {
              add(ContactUpdatedReceived(contact: contact));
            }
          } catch (e) {
            AppLogger.error('Failed to parse contact_updated payload', e);
          }
        }
      } else if (message.type == SignalingMessageType.contactAdded) {
        // Fallback: if contact_updated is not received, refresh manually
        // This is less efficient but provides backward compatibility
        add(const ContactsRefreshRequested());
      }
    });
  }

  /// Parse ContactEntity from WebSocket payload
  ContactEntity? _parseContactFromPayload(Map<String, dynamic> json) {
    try {
      // Import ContactModel for parsing
      final contactModel = ContactModel.fromJson(json);
      return contactModel;
    } catch (e) {
      AppLogger.error('Failed to parse contact from payload', e);
      return null;
    }
  }

  Future<void> _onLoadRequested(
    ContactsLoadRequested event,
    Emitter<ContactsState> emit,
  ) async {
    try {
      if (!emit.isDone) {
        emit(const ContactsState.loading());
      }

      final result = await _getContactsUseCase();

      result.fold(
        (failure) {
          if (emit.isDone) return;
          final errorMessage = ErrorFormatter.format(failure.message);
          AppLogger.error('Failed to load contacts', failure);
          emit(ContactsState.error(errorMessage));
        },
        (contacts) {
          if (emit.isDone) return;
          emit(ContactsState.loaded(contacts));
        },
      );
    } catch (e, stackTrace) {
      AppLogger.error('Unexpected error in _onLoadRequested', e, stackTrace);
      if (!emit.isDone) {
        emit(const ContactsState.error('Произошла ошибка при загрузке контактов'));
      }
    }
  }

  Future<void> _onAddRequested(
    ContactAddRequested event,
    Emitter<ContactsState> emit,
  ) async {
    try {
      AppLogger.debug('_onAddRequested: Starting to add contact ${event.userId}');
      
      // Show adding state while processing
      if (!emit.isDone) {
        emit(ContactsState.adding(state.contacts));
      }

      final result = await _addContactUseCase(AddContactParams(event.userId));
      AppLogger.debug('_onAddRequested: Use case completed');

      result.fold(
        (failure) {
          if (emit.isDone) {
            AppLogger.warning('_onAddRequested: Emit is done, skipping error state');
            return;
          }
          final errorMessage = ErrorFormatter.format(failure.message);
          AppLogger.error('Failed to add contact', failure);
          emit(ContactsState.error(errorMessage));
          // Reload contacts to get current state
          add(const ContactsLoadRequested());
        },
        (contact) {
          if (emit.isDone) {
            AppLogger.warning('_onAddRequested: Emit is done, skipping success state');
            return;
          }
          try {
            AppLogger.debug('_onAddRequested: Contact received: ${contact.id}, ${contact.user.name}');
            
            // Check if contact already exists to avoid duplicates
            final existingIndex = state.contacts.indexWhere((c) => c.user.id == contact.user.id);
            List<ContactEntity> updatedContacts;
            
            if (existingIndex >= 0) {
              AppLogger.debug('_onAddRequested: Contact already exists, updating at index $existingIndex');
              // Update existing contact
              updatedContacts = List<ContactEntity>.from(state.contacts);
              updatedContacts[existingIndex] = contact;
            } else {
              AppLogger.debug('_onAddRequested: Adding new contact to list');
              // Add new contact to the list
              updatedContacts = [...state.contacts, contact];
            }
            
            AppLogger.debug('_onAddRequested: Emitting loaded state with ${updatedContacts.length} contacts');
            emit(ContactsState.loaded(updatedContacts));
            AppLogger.debug('Contact added successfully: ${contact.user.name}');
          } catch (e, stackTrace) {
            AppLogger.error('Error updating contacts list after adding', e, stackTrace);
            if (!emit.isDone) {
              emit(const ContactsState.error('Ошибка при обновлении списка контактов'));
            }
            // Fallback: reload contacts
            add(const ContactsLoadRequested());
          }
        },
      );
    } catch (e, stackTrace) {
      AppLogger.error('Unexpected error in _onAddRequested', e, stackTrace);
      if (!emit.isDone) {
        emit(const ContactsState.error('Произошла ошибка при добавлении контакта'));
      }
    }
  }

  Future<void> _onRemoveRequested(
    ContactRemoveRequested event,
    Emitter<ContactsState> emit,
  ) async {
    try {
      // Show removing state while processing
      if (!emit.isDone) {
        emit(ContactsState.removing(state.contacts));
      }

      final result = await _removeContactUseCase(RemoveContactParams(event.userId));

      result.fold(
        (failure) {
          if (emit.isDone) return;
          final errorMessage = ErrorFormatter.format(failure.message);
          AppLogger.error('Failed to remove contact', failure);
          emit(ContactsState.error(errorMessage));
          // Reload contacts to get current state
          add(const ContactsLoadRequested());
        },
        (_) {
          if (emit.isDone) return;
          // Remove contact from the list
          final updatedContacts = state.contacts
              .where((contact) => contact.user.id != event.userId)
              .toList();
          emit(ContactsState.loaded(updatedContacts));
        },
      );
    } catch (e, stackTrace) {
      AppLogger.error('Unexpected error in _onRemoveRequested', e, stackTrace);
      if (!emit.isDone) {
        emit(const ContactsState.error('Произошла ошибка при удалении контакта'));
      }
    }
  }

  Future<void> _onRefreshRequested(
    ContactsRefreshRequested event,
    Emitter<ContactsState> emit,
  ) async {
    try {
      // Keep current contacts while refreshing
      final currentContacts = state.contacts;

      final result = await _getContactsUseCase();

      result.fold(
        (failure) {
          if (emit.isDone) return;
          AppLogger.error('Failed to refresh contacts', failure);
          // Don't change state on refresh error, keep current contacts
          emit(ContactsState.loaded(currentContacts));
        },
        (contacts) {
          if (emit.isDone) return;
          emit(ContactsState.loaded(contacts));
        },
      );
    } catch (e, stackTrace) {
      AppLogger.error('Unexpected error in _onRefreshRequested', e, stackTrace);
      if (!emit.isDone) {
        // Keep current contacts on error
        emit(ContactsState.loaded(state.contacts));
      }
    }
  }

  void _onContactUpdated(
    ContactUpdatedReceived event,
    Emitter<ContactsState> emit,
  ) {
    final contacts = List<ContactEntity>.from(state.contacts);
    
    // Find existing contact by user id
    final index = contacts.indexWhere(
      (c) => c.user.id == event.contact.user.id,
    );

    if (index >= 0) {
      // Update existing contact
      contacts[index] = event.contact;
    } else {
      // New contact - add to list
      contacts.add(event.contact);
    }

    emit(ContactsState.loaded(contacts));
  }

  @override
  Future<void> close() {
    _signalingSubscription?.cancel();
    return super.close();
  }
}
