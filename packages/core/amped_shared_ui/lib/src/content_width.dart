import "dart:math";

import "package:material_ui/material_ui.dart";

/// The widest a page's contents get, so that on a tablet, or a phone on its
/// side, they don't stretch from edge to edge. Material's bottom sheets stop
/// there too.
const maxContentWidth = 640.0;

/// [child] no wider than [maxWidth], in the middle, as high as it is.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    required this.child,
    this.maxWidth = maxContentWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// A list whose rows are no wider than [maxContentWidth]. The margins this
/// leaves are part of the list, so a swipe in them scrolls it too: [builder]
/// gives the list the padding that makes them, around [padding].
class ContentWidthList extends StatelessWidget {
  const ContentWidthList({
    required this.builder,
    this.padding = EdgeInsets.zero,
    this.maxWidth = maxContentWidth,
    super.key,
  });

  /// How wide the rows get; [double.infinity] lets them fill the list.
  final double maxWidth;

  final EdgeInsets padding;
  final Widget Function(EdgeInsets padding) builder;

  @override
  // The system's insets are taken once, around the list: its rows would
  // each add them again, far from the edge that has them.
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: LayoutBuilder(
      builder: (context, box) {
        final margin = maxWidth.isInfinite
            ? 0.0
            : max(0.0, (box.maxWidth - maxWidth) / 2);
        return builder(padding + EdgeInsets.symmetric(horizontal: margin));
      },
    ),
  );
}
