import "package:flutter/widgets.dart";

/// The part of the picture the drawing editor shows, for the preview to mark
/// and to move.
class CanvasView extends ChangeNotifier {
  Rect? _visible;

  /// Moves the editor to have the pixel in its middle.
  ValueChanged<Offset>? pan;

  /// What is shown, in pixels of the picture; null before it is known.
  Rect? get visible => _visible;

  set visible(Rect? rect) {
    if (rect == _visible) return;
    _visible = rect;
    notifyListeners();
  }
}
