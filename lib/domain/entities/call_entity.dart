import 'package:equatable/equatable.dart';

/// Domain entity for a call record
class CallEntity extends Equatable {
  final String id;
  final String callerId;
  final String calleeId;
  final String callType; // "video" | "audio"
  final String status; // "ringing" | "active" | "ended" | "missed"
  final String? endReason; // "completed" | "missed" | "declined" | "failed" | "busy"
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int duration; // seconds
  final DateTime createdAt;

  const CallEntity({
    required this.id,
    required this.callerId,
    required this.calleeId,
    required this.callType,
    required this.status,
    this.endReason,
    this.startedAt,
    this.endedAt,
    this.duration = 0,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, callerId, calleeId, callType, status, endReason, startedAt, endedAt, duration, createdAt];
}
