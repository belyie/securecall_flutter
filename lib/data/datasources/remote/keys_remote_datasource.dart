import 'dart:convert';
import 'dart:typed_data';

import '../../../core/error/exceptions.dart';
import 'dio_client.dart';

abstract class KeysRemoteDataSource {
  Future<Uint8List> getPublicKey(String userId);
  Future<void> uploadPreKeyBundle(Map<String, dynamic> bundle);
}

class KeysRemoteDataSourceImpl implements KeysRemoteDataSource {
  final DioClient _dioClient;

  KeysRemoteDataSourceImpl(this._dioClient);

  @override
  Future<Uint8List> getPublicKey(String userId) async {
    try {
      final response = await _dioClient.get<Map<String, dynamic>>(
        '/api/v1/keys/$userId',
      );
      final data = response.data;
      if (data == null) {
        throw const ServerException(message: 'Empty keys response');
      }

      Uint8List? publicKey;
      final pk = data['public_key'];
      if (pk is String) {
        publicKey = Uint8List.fromList(base64.decode(pk));
      } else if (pk is List) {
        publicKey = Uint8List.fromList(List<int>.from(pk));
      }
      final preKey = data['pre_key'];
      if (publicKey == null && preKey is String) {
        publicKey = Uint8List.fromList(base64.decode(preKey));
      } else if (publicKey == null && preKey is List) {
        publicKey = Uint8List.fromList(List<int>.from(preKey));
      }
      final signedPreKey = data['signed_pre_key'];
      if (publicKey == null && signedPreKey is Map) {
        final spk = signedPreKey['public_key'] ?? signedPreKey['key'];
        if (spk is String) {
          publicKey = Uint8List.fromList(base64.decode(spk));
        } else if (spk is List) {
          publicKey = Uint8List.fromList(List<int>.from(spk));
        }
      }

      if (publicKey == null || publicKey.length != 32) {
        throw const ServerException(
          message: 'Invalid or missing X25519 public key (expected 32 bytes)',
          statusCode: null,
        );
      }
      return publicKey;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> uploadPreKeyBundle(Map<String, dynamic> bundle) async {
    try {
      await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/keys',
        data: bundle,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}
