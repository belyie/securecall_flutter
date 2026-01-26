import '../../../core/error/exceptions.dart';
import '../../../core/utils/logger.dart';
import '../../models/contact_model.dart';
import 'dio_client.dart';

/// Contact remote data source interface
abstract class ContactRemoteDataSource {
  /// Get all contacts
  Future<List<ContactModel>> getContacts();

  /// Add a contact by user ID
  Future<ContactModel> addContact(String userId);

  /// Remove a contact by user ID
  Future<void> removeContact(String userId);
}

/// Contact remote data source implementation
class ContactRemoteDataSourceImpl implements ContactRemoteDataSource {
  final DioClient _dioClient;

  ContactRemoteDataSourceImpl(this._dioClient);

  @override
  Future<List<ContactModel>> getContacts() async {
    try {
      final response = await _dioClient.get('/api/v1/contacts');
      
      AppLogger.debug('getContacts: Response received, status: ${response.statusCode}');
      AppLogger.debug('getContacts: Response data type: ${response.data.runtimeType}');
      AppLogger.debug('getContacts: Response data: ${response.data}');

      if (response.data == null) {
        AppLogger.warning('getContacts: Response data is null');
        return [];
      }

      List<dynamic> contactsData;
      
      // Handle different response formats
      if (response.data is List) {
        // Server returns array directly: [...]
        contactsData = response.data as List<dynamic>;
      } else if (response.data is Map) {
        // Server returns object with contacts: {contacts: [...]}
        final dataMap = response.data as Map<String, dynamic>;
        if (dataMap.containsKey('contacts')) {
          contactsData = dataMap['contacts'] as List<dynamic>? ?? [];
        } else if (dataMap.containsKey('data')) {
          // Alternative format: {data: [...]}
          contactsData = dataMap['data'] as List<dynamic>? ?? [];
        } else {
          AppLogger.warning('getContacts: Unknown response format: $dataMap');
          return [];
        }
      } else {
        AppLogger.warning('getContacts: Unexpected response type: ${response.data.runtimeType}');
        return [];
      }
      
      if (contactsData.isEmpty) {
        return [];
      }
      
      return contactsData
          .map((json) {
            try {
              return ContactModel.fromJson(json as Map<String, dynamic>);
            } catch (e, stackTrace) {
              AppLogger.error('Failed to parse contact: $json', e, stackTrace);
              rethrow;
            }
          })
          .toList();
    } on AppException {
      rethrow;
    } catch (e, stackTrace) {
      AppLogger.error('getContacts: Unexpected error', e, stackTrace);
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<ContactModel> addContact(String userId) async {
    try {
      final response = await _dioClient.post(
        '/api/v1/contacts',
        data: {'user_id': userId},
      );

      AppLogger.debug('addContact: Response received, status: ${response.statusCode}');
      AppLogger.debug('addContact: Response data type: ${response.data.runtimeType}');
      AppLogger.debug('addContact: Response data: ${response.data}');

      if (response.data == null) {
        throw const ServerException(message: 'Response data is null');
      }

      Map<String, dynamic> contactData;
      
      // Handle different response formats
      if (response.data is Map) {
        final dataMap = response.data as Map<String, dynamic>;
        // Check if contact is wrapped in 'contact' or 'data' key
        if (dataMap.containsKey('contact')) {
          contactData = dataMap['contact'] as Map<String, dynamic>;
        } else if (dataMap.containsKey('data')) {
          contactData = dataMap['data'] as Map<String, dynamic>;
        } else {
          // Contact data is directly in response
          contactData = dataMap;
        }
      } else {
        throw ServerException(
          message: 'Unexpected response type: ${response.data.runtimeType}',
        );
      }

      AppLogger.debug('addContact: Parsing contact data: $contactData');
      final contact = ContactModel.fromJson(contactData);
      AppLogger.debug('addContact: Contact parsed successfully: ${contact.id}, ${contact.user.name}');
      return contact;
    } on FormatException catch (e, stackTrace) {
      AppLogger.error('addContact: Format error while parsing contact', e, stackTrace);
      throw ServerException(message: 'Ошибка обработки данных контакта: ${e.message}');
    } on AppException {
      rethrow;
    } catch (e, stackTrace) {
      AppLogger.error('addContact: Unexpected error', e, stackTrace);
      throw ServerException(message: 'Неожиданная ошибка: ${e.toString()}');
    }
  }

  @override
  Future<void> removeContact(String userId) async {
    try {
      await _dioClient.delete(
        '/api/v1/contacts/$userId',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}
