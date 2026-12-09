import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";

/// The skin's window frame around the Media Library: the desktop library's
/// (`gen.bmp`), drawn at the scale of the player's windows around contents
/// that keep their own, touch, size.
class MobileLibraryFrame extends StatelessWidget {
  const MobileLibraryFrame({
    required this.skin,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    required this.child,
    super.key,
  });

  /// The least and most the frame is scaled: a window as wide as a phone has
  /// the scale of the player's windows, which are 275 wide in the skin; a
  /// wider one's frame stops growing.
  static const double minScale = 1;
  static const double maxScale = 1.5;

  /// How wide the frame's close button is to a finger.
  static const double closeTarget = 40;

  /// The least tall a window's close button is to a finger.
  static const double closeMinHeight = 32;

  static double scaleFor(double width) =>
      (width / SkinWindow.main.defaultSize.width).clamp(minScale, maxScale);

  final ClassicSkinData skin;
  final String title;

  /// What the close button does, for screen readers.
  final String closeLabel;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = scaleFor(box.maxWidth);
      final size = box.biggest / scale;
      final insets = embedWindowInsets * scale;
      return Stack(
        children: [
          // No filterQuality on the transform: with one, the skin's sprites
          // can draw black when the frame is scrolled partly off screen. The
          // sprites are drawn unfiltered by themselves.
          Positioned.fill(
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topLeft,
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: size.width,
                maxWidth: size.width,
                minHeight: size.height,
                maxHeight: size.height,
                child: ClassicHandheld(
                  child: SkinButtonScope(
                    child: LibraryWindow(
                      host: _FrameHost(skin, size, onClose),
                      title: title,
                      content: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: insets,
              child: ClipRect(child: child),
            ),
          ),
          // The skin's close button is a few pixels: all of the corner it is
          // in closes.
          Positioned(
            top: 0,
            right: 0,
            width: closeTarget,
            height: max(insets.top, closeMinHeight),
            child: Semantics(
              button: true,
              label: closeLabel,
              child: GestureDetector(
                key: const ValueKey("library-close"),
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// What the frame asks of its window: the skin, how big it is, and closing.
class _FrameHost implements ClassicHost {
  const _FrameHost(this.skin, this.size, this.onClose);

  @override
  final ClassicSkinData skin;
  final Size size;
  final VoidCallback onClose;

  @override
  Size baseSize(SkinWindow window) => size;

  @override
  Size fullSize(SkinWindow window) => size;

  @override
  void setOpen(SkinWindow window, bool open) {
    if (!open) onClose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
