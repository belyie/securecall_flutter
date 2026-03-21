import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../../entities/message_entity.dart';
import '../../repositories/media_repository.dart';
import '../../repositories/message_repository.dart';

class SendVoiceMessageUseCase implements UseCase<MessageEntity, SendVoiceMessageParams> {
  final MediaRepository _mediaRepository;
  final MessageRepository _messageRepository;

  SendVoiceMessageUseCase(this._mediaRepository, this._messageRepository);

  @override
  Future<Either<Failure, MessageEntity>> call(SendVoiceMessageParams params) async {
    final uploadResult = await _mediaRepository.uploadFile(
      params.filePath,
      recipientId: params.peerId,
      fileType: 'voice',
    );
    return uploadResult.fold(
      (failure) => Left(failure),
      (mediaFileId) => _messageRepository.sendMessage(
        peerId: params.peerId,
        content: '',
        mediaFileId: mediaFileId,
        messageType: 'voice',
      ),
    );
  }
}

class SendVoiceMessageParams extends Equatable {
  final String peerId;
  final String filePath;

  const SendVoiceMessageParams({
    required this.peerId,
    required this.filePath,
  });

  @override
  List<Object?> get props => [peerId, filePath];
}
