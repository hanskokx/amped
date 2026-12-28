import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "menu.dart";

/// Opens a [StudioMenuBox] with its top left corner at [at], moved to stay on
/// the screen, and completes with what was chosen, or null.
Future<T?> showStudioMenu<T>({
  required BuildContext context,
  required Offset at,
  required List<StudioMenuEntry<T>> entries,
  required String barrierLabel,
  double width = 220,
  bool checkColumn = false,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: barrierLabel,
  barrierColor: const Color(0x00000000),
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => StudioBrightness(
    child: CustomSingleChildLayout(
      delegate: _AtPoint(at, width),
      child: StudioMenuBox<T>(
        entries: entries,
        joined: false,
        checkColumn: checkColumn,
        onSelected: (value) => Navigator.of(context).pop(value),
        onClose: () => Navigator.of(context).pop(),
      ),
    ),
  ),
);

class _AtPoint extends SingleChildLayoutDelegate {
  const _AtPoint(this.at, this.width);

  final Offset at;
  final double width;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: width).enforce(constraints.loosen());

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    at.dx.clamp(0, size.width - childSize.width),
    at.dy.clamp(0, size.height - childSize.height),
  );

  @override
  bool shouldRelayout(_AtPoint old) => old.at != at || old.width != width;
}
