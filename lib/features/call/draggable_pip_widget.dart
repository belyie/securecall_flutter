import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../presentation/blocs/call_ui/call_ui_bloc.dart';

class DraggablePipWidget extends StatelessWidget {
  final RTCVideoRenderer renderer;
  final Size pipSize;
  final EdgeInsets padding;

  const DraggablePipWidget({
    super.key,
    required this.renderer,
    this.pipSize = const Size(100, 140),
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final topSafe = mediaQuery.padding.top;
    final bottomSafe = mediaQuery.padding.bottom;
    final screenSize = mediaQuery.size;

    return BlocBuilder<CallUiBloc, CallUiState>(
      builder: (context, state) {
        final position = _computePosition(
          state.pipCorner,
          state.dragOffset,
          screenSize,
          topSafe,
          bottomSafe,
        );
        return Positioned(
          left: position.dx,
          top: position.dy,
          child: GestureDetector(
            onPanStart: (_) {
              context.read<CallUiBloc>().add(const CallUiPipDragStarted());
            },
            onPanUpdate: (d) {
              context.read<CallUiBloc>().add(CallUiPipDragUpdated(d.delta));
            },
            onPanEnd: (_) {
              final center = Offset(
                position.dx + pipSize.width / 2,
                position.dy + pipSize.height / 2,
              );
              context.read<CallUiBloc>().add(
                    CallUiPipDragEnded(center, screenSize, topSafe, bottomSafe),
                  );
            },
            child: Container(
              width: pipSize.width,
              height: pipSize.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: RTCVideoView(
                  renderer,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Offset _computePosition(
    PipCorner corner,
    Offset? dragOffset,
    Size screenSize,
    double topSafe,
    double bottomSafe,
  ) {
    const p = 16.0;
    final top = topSafe + p;
    final bottom = screenSize.height - pipSize.height - bottomSafe - p;
    final left = p;
    final right = screenSize.width - pipSize.width - p;

    Offset base;
    switch (corner) {
      case PipCorner.topRight:
        base = Offset(right, top);
        break;
      case PipCorner.topLeft:
        base = Offset(left, top);
        break;
      case PipCorner.bottomRight:
        base = Offset(right, bottom);
        break;
      case PipCorner.bottomLeft:
        base = Offset(left, bottom);
        break;
    }
    if (dragOffset != null) {
      return base + dragOffset;
    }
    return base;
  }
}
