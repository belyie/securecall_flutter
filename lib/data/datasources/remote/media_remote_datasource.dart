import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/crypto/media_encryption.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/utils/logger.dart';
import '../../datasources/local/secure_storage_service.dart';
import 'dio_client.dart';
import 'keys_remote_datasource.dart';

abstract class MediaRemoteDataSource {
  Future<String> uploadFile(File file, String recipientId, String fileType);
  Future<String> downloadToCache(String mediaFileId);
}

class MediaRemoteDataSourceImpl implements MediaRemoteDataSource {
  final DioClient _dioClient;
  final KeysRemoteDataSource _keysDataSource;
  final SecureStorageService _secureStorage;

  MediaRemoteDataSourceImpl(
    this._dioClient,
    this._keysDataSource,
    this._secureStorage,
  );

  @override
  Future<String> uploadFile(File file, String recipientId, String fileType) async {
    try {
      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/media/upload',
        data: await _createFormData(file, recipientId, fileType),
      );

      final mediaFileId = response.data?['media_file_id'] as String? ??
          response.data?['id'] as String?;
      if (mediaFileId == null || mediaFileId.isEmpty) {
        throw const ServerException(message: 'No media_file_id in response');
      }
      return mediaFileId;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  /// Downloads media to cache. Supports two backend response formats:
  /// 1. GET ?format=json → {"data":"base64","encryption_key_encrypted":"...","encryption_iv":"..."}
  /// 2. GET (bytes) + headers x-encryption-key-encrypted, x-encryption-iv
  /// Fallback: raw bytes (no decryption; for backends that return plain content).
  @override
  Future<String> downloadToCache(String mediaFileId) async {
    try {
      final dir = Directory.systemTemp;
      final file = File('${dir.path}/voice_$mediaFileId.m4a');
      if (await file.exists()) return file.path;

      Uint8List bytes;
      try {
        final jsonResponse = await _dioClient.get<Map<String, dynamic>>(
          '/api/v1/media/$mediaFileId',
          queryParameters: {'format': 'json'},
          options: Options(responseType: ResponseType.json),
        );
        final data = jsonResponse.data;
        if (data == null) throw const ServerException(message: 'Empty media response');

        final encKey = data['encryption_key_encrypted'] as String?;
        final encIv = data['encryption_iv'] as String?;
        final dataBase64 = data['data'] as String? ?? data['file'] as String? ?? data['content'] as String?;
        if (dataBase64 == null || dataBase64.isEmpty) {
          throw const ServerException(message: 'No media data in response');
        }
        final encryptedBytes = Uint8List.fromList(base64.decode(dataBase64));

        if (encKey != null && encIv != null && encKey.isNotEmpty && encIv.isNotEmpty) {
          bytes = await _decryptMedia(encryptedBytes, encKey, encIv);
        } else {
          bytes = encryptedBytes;
        }
        await file.writeAsBytes(bytes, flush: true);
        return file.path;
      } on DioException catch (e) {
        AppLogger.debug(
          'Media JSON format not available: ${e.type} ${e.message}',
        );
      } on FormatException catch (e) {
        AppLogger.debug('Media JSON parse/format error: $e');
      } on AppException catch (e) {
        AppLogger.debug('Media JSON request failed: ${e.message}');
      } catch (e, st) {
        AppLogger.debug('Media JSON path failed, trying bytes: $e');
        AppLogger.debug('Stack: $st');
      }

      final response = await _dioClient.get<List<int>>(
        '/api/v1/media/$mediaFileId',
        options: Options(responseType: ResponseType.bytes),
      );
      var rawBytes = response.data;
      if (rawBytes == null || rawBytes.isEmpty) {
        throw const ServerException(message: 'Empty media response');
      }
      bytes = Uint8List.fromList(rawBytes);

      final encKeyHeader = response.headers.value('x-encryption-key-encrypted');
      final encIvHeader = response.headers.value('x-encryption-iv');
      if (encKeyHeader != null && encIvHeader != null &&
          encKeyHeader.isNotEmpty && encIvHeader.isNotEmpty) {
        bytes = await _decryptMedia(bytes, encKeyHeader, encIvHeader);
      }

      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  Future<Uint8List> _decryptMedia(
    Uint8List encryptedBytes,
    String encryptionKeyEncrypted,
    String encryptionIv,
  ) async {
    final preKey = await _secureStorage.getPreKeyPair(1);
    final identityKey = await _secureStorage.getIdentityKeyPair();
    Uint8List? privateKey = preKey?['private'];
    if (privateKey == null) privateKey = identityKey?['private'];
    if (privateKey == null) {
      throw ServerException(
        message: 'Cannot decrypt media: no decryption key. Re-login may help.',
      );
    }
    try {
      return await MediaEncryption.decryptAsRecipient(
        encryptedBytes,
        encryptionKeyEncrypted,
        encryptionIv,
        privateKey,
      );
    } catch (e) {
      AppLogger.warning('Media decryption failed: $e');
      rethrow;
    }
  }

  Future<FormData> _createFormData(File file, String recipientId, String fileType) async {
    final plaintext = await file.readAsBytes();
    final recipientPublicKey = await _keysDataSource.getPublicKey(recipientId);
    final result = await MediaEncryption.encryptForRecipient(plaintext, recipientPublicKey);

    final fileName = file.path.split(Platform.pathSeparator).last;
    return FormData.fromMap({
      'file': MultipartFile.fromBytes(
        result.encryptedBytes,
        filename: fileName,
      ),
      'file_type': fileType,
      'encryption_key_encrypted': result.encryptionKeyEncrypted,
      'encryption_iv': result.encryptionIv,
    });
  }
}
