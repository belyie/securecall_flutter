import 'dart:io';

import 'package:dartz/dartz.dart';

import '../../core/error/exceptions.dart';
import '../../core/error/failures.dart';
import '../../core/services/sent_voice_cache.dart';
import '../../domain/repositories/media_repository.dart';
import '../datasources/remote/media_remote_datasource.dart';

class MediaRepositoryImpl implements MediaRepository {
  final MediaRemoteDataSource _remoteDataSource;
  final SentVoiceCache _sentVoiceCache;

  MediaRepositoryImpl(this._remoteDataSource, this._sentVoiceCache);

  @override
  Future<Either<Failure, String>> uploadFile(
    String filePath, {
    required String recipientId,
    required String fileType,
  }) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return const Left(ServerFailure(message: 'File does not exist'));
      }
      final mediaFileId = await _remoteDataSource.uploadFile(file, recipientId, fileType);
      if (fileType == 'voice') {
        await _sentVoiceCache.save(mediaFileId, filePath);
      }
      return Right(mediaFileId);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, String>> downloadToCache(
    String mediaFileId, {
    bool isFromMe = false,
  }) async {
    try {
      if (isFromMe) {
        final cached = await _sentVoiceCache.getPath(mediaFileId);
        if (cached != null) return Right(cached);
      }
      final path = await _remoteDataSource.downloadToCache(mediaFileId);
      return Right(path);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } on AppException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(
        message: e is FormatException ? 'Invalid media format' : e.toString(),
      ));
    }
  }
}
