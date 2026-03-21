import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'call_ui_event.dart';
part 'call_ui_state.dart';

class CallUiBloc extends Bloc<CallUiEvent, CallUiState> {
  CallUiBloc() : super(const CallUiState()) {
    on<CallUiPipCornerChanged>(_onPipCornerChanged);
    on<CallUiPipDragStarted>(_onPipDragStarted);
    on<CallUiPipDragUpdated>(_onPipDragUpdated);
    on<CallUiPipDragEnded>(_onPipDragEnded);
  }

  void _onPipCornerChanged(CallUiPipCornerChanged event, Emitter<CallUiState> emit) {
    emit(state.copyWith(pipCorner: PipCorner.fromIndex(event.corner)));
  }

  void _onPipDragStarted(CallUiPipDragStarted event, Emitter<CallUiState> emit) {
    emit(state.copyWith(dragOffset: Offset.zero));
  }

  void _onPipDragUpdated(CallUiPipDragUpdated event, Emitter<CallUiState> emit) {
    final prev = state.dragOffset ?? Offset.zero;
    emit(state.copyWith(dragOffset: prev + event.delta));
  }

  void _onPipDragEnded(CallUiPipDragEnded event, Emitter<CallUiState> emit) {
    final corner = _nearestCorner(
      event.position,
      event.screenSize,
      const Size(100, 140),
      event.topSafe,
      event.bottomSafe,
    );
    emit(state.copyWith(pipCorner: corner, clearDragOffset: true));
  }

  PipCorner _nearestCorner(Offset center, Size screenSize, Size pipSize, double topSafe, double bottomSafe) {
    const p = 16.0;
    final top = topSafe + p;
    final bottom = screenSize.height - pipSize.height - bottomSafe - p;
    const left = p;
    final right = screenSize.width - pipSize.width - p;
    final corners = [
      Offset(right, top),
      Offset(left, top),
      Offset(right, bottom),
      Offset(left, bottom),
    ];
    var nearest = 0;
    var minDist = double.infinity;
    for (var i = 0; i < 4; i++) {
      final cornerCenter = Offset(
        corners[i].dx + pipSize.width / 2,
        corners[i].dy + pipSize.height / 2,
      );
      final d = (center - cornerCenter).distance;
      if (d < minDist) {
        minDist = d;
        nearest = i;
      }
    }
    return PipCorner.fromIndex(nearest);
  }
}
