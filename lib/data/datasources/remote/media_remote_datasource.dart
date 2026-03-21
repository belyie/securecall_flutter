import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/crypto/media_encryption.dart';
import '../../../core/error/exceptions.dart';
import 'dio_client.dart';
import 'keys_remote_datasource.dart';

abstract class MediaRemoteDataSource {
  Future<String> uploadFile(File file, String recipientId, String fileType);
  Future<String> downloadToCache(String mediaFileId);
}

class MediaRemoteDataSourceImpl implements MediaRemoteDataSource {
  final DioClient _dioClient;
  final KeysRemoteDataSource _keysDataSource;

  MediaRemoteDataSourceImpl(this._dioClient, this._keysDataSource);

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

  @override
  Future<String> downloadToCache(String mediaFileId) async {
    try {
      final dir = Directory.systemTemp;
      final file = File('${dir.path}/voice_$mediaFileId.m4a');
      if (await file.exists()) return file.path;
      final response = await _dioClient.get<List<int>>(
        '/api/v1/media/$mediaFileId',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ServerException(message: 'Empty media response');
      }
      await file.writeAsBytes(bytes);
      return file.path;
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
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
