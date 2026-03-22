import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';

abstract class MediaRepository {
  Future<Either<Failure, String>> uploadFile(
    String filePath, {
    required String recipientId,
    required String fileType,
  });
  Future<Either<Failure, String>> downloadToCache(
    String mediaFileId, {
    bool isFromMe = false,
  });
}
