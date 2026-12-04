import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Lets a vertical drag on [child], which floats above a scroll view, scroll
/// that view through [controller], with the same feel and fling as dragging
/// the page itself. Taps on [child] still reach it.
class AppScrollForwarder extends StatefulWidget {
  const AppScrollForwarder({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  State<AppScrollForwarder> createState() => _AppScrollForwarderState();
}

class _AppScrollForwarderState extends State<AppScrollForwarder> {
  Drag? _drag;

  void _start(DragStartDetails details) {
    if (!widget.controller.hasClients) return;
    _drag = widget.controller.position.drag(details, () => _drag = null);
  }

  void _update(DragUpdateDetails details) => _drag?.update(details);

  void _end(DragEndDetails details) => _drag?.end(details);

  void _cancel() => _drag?.cancel();

  @override
  void dispose() {
    _drag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The page itself offers the scroll actions to screen readers.
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        VerticalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<VerticalDragGestureRecognizer>(
              VerticalDragGestureRecognizer.new,
              (recognizer) {
                recognizer.onStart = _start;
                recognizer.onUpdate = _update;
                recognizer.onEnd = _end;
                recognizer.onCancel = _cancel;
              },
            ),
      },
      child: widget.child,
    );
  }
}
