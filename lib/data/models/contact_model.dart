import '../../core/utils/logger.dart';
import '../../domain/entities/contact_entity.dart';
import 'user_model.dart';

/// Contact model - data layer representation
class ContactModel extends ContactEntity {
  const ContactModel({
    required super.id,
    required super.user,
    required super.addedAt,
  });

  /// Create ContactModel from JSON
  factory ContactModel.fromJson(Map<String, dynamic> json) {
    try {
      // Handle different field name variations
      final addedAtField = json['added_at'] ?? 
                          json['addedAt'] ?? 
                          json['created_at'] ?? 
                          json['createdAt'];
      
      if (addedAtField == null) {
        throw FormatException('Missing added_at field in contact JSON: $json');
      }

      DateTime addedAt;
      if (addedAtField is String) {
        try {
          addedAt = DateTime.parse(addedAtField);
        } catch (e) {
          AppLogger.warning('Failed to parse added_at: $addedAtField, using current time');
          addedAt = DateTime.now();
        }
      } else if (addedAtField is int) {
        addedAt = DateTime.fromMillisecondsSinceEpoch(addedAtField);
      } else {
        AppLogger.warning('Unexpected added_at type: ${addedAtField.runtimeType}, using current time');
        addedAt = DateTime.now();
      }

      // Handle user field - can be nested or flat
      UserModel user;
      if (json.containsKey('user') && json['user'] is Map) {
        // User is nested in 'user' field
        user = UserModel.fromJson(json['user'] as Map<String, dynamic>);
      } else if (json.containsKey('username') || json.containsKey('name')) {
        // User data is directly in contact object (flat structure)
        // Extract only user-related fields
        final userJson = <String, dynamic>{
          'id': json['id'] ?? json['user_id'] ?? '',
          'username': json['username'] ?? '',
          'name': json['name'] ?? '',
          'photo_url': json['photo_url'],
          // Use user_created_at if available, otherwise use created_at (but not added_at)
          'created_at': json['user_created_at'] ?? 
                       (json.containsKey('created_at') && !json.containsKey('added_at') 
                           ? json['created_at'] 
                           : DateTime.now().toIso8601String()),
        };
        user = UserModel.fromJson(userJson);
      } else {
        throw FormatException('Missing user data in contact JSON: $json');
      }

      final contactId = json['id']?.toString() ?? json['contact_id']?.toString() ?? '';
      if (contactId.isEmpty) {
        throw FormatException('Missing contact id in JSON: $json');
      }
      
      AppLogger.debug('ContactModel.fromJson: Parsed contact id=$contactId, user=${user.name}, addedAt=$addedAt');
      
      return ContactModel(
        id: contactId,
        user: user,
        addedAt: addedAt,
      );
    } catch (e, stackTrace) {
      AppLogger.error('ContactModel.fromJson: Failed to parse', e, stackTrace);
      throw FormatException(
        'Failed to parse ContactModel from JSON: $json. Error: $e\nStackTrace: $stackTrace',
        json,
      );
    }
  }

  /// Convert ContactModel to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': (user as UserModel).toJson(),
      'added_at': addedAt.toIso8601String(),
    };
  }
}
