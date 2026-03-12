part of 'call_ui_bloc.dart';

enum PipCorner {
  topRight(0),
  topLeft(1),
  bottomRight(2),
  bottomLeft(3);

  const PipCorner(this.cornerIndex);
  final int cornerIndex;

  static PipCorner fromIndex(int i) {
    return PipCorner.values[i.clamp(0, 3)];
  }
}

class CallUiState extends Equatable {
  final PipCorner pipCorner;
  final Offset? dragOffset;

  const CallUiState({this.pipCorner = PipCorner.topRight, this.dragOffset});

  CallUiState copyWith({PipCorner? pipCorner, Offset? dragOffset, bool clearDragOffset = false}) {
    return CallUiState(
      pipCorner: pipCorner ?? this.pipCorner,
      dragOffset: clearDragOffset ? null : (dragOffset ?? this.dragOffset),
    );
  }

  @override
  List<Object?> get props => [pipCorner, dragOffset];
}
