part of 'call_ui_bloc.dart';

sealed class CallUiEvent extends Equatable {
  const CallUiEvent();

  @override
  List<Object?> get props => [];
}

final class CallUiPipCornerChanged extends CallUiEvent {
  final int corner;

  const CallUiPipCornerChanged(this.corner);

  @override
  List<Object?> get props => [corner];
}

final class CallUiPipDragStarted extends CallUiEvent {
  const CallUiPipDragStarted();
}

final class CallUiPipDragUpdated extends CallUiEvent {
  final Offset delta;

  const CallUiPipDragUpdated(this.delta);

  @override
  List<Object?> get props => [delta];
}

final class CallUiPipDragEnded extends CallUiEvent {
  final Offset position;
  final Size screenSize;
  final double topSafe;
  final double bottomSafe;

  const CallUiPipDragEnded(this.position, this.screenSize, this.topSafe, this.bottomSafe);

  @override
  List<Object?> get props => [position, screenSize, topSafe, bottomSafe];
}
