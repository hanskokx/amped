import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter/rendering.dart" show OrdinalSortKey;
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

/// The first-run guide: over [child], it points at the main window's menu
/// button and says that it opens the main menu. It goes for good when that
/// button is tapped, which opens the menu, or when it is closed.
///
/// It shows only while its route is on top, so it waits behind dialogs,
/// sheets and pages, and only while the button is on the screen. Wherever
/// the button moves, the guide follows.
class MobileMenuGuide extends StatefulWidget {
  const MobileMenuGuide({
    required this.onOpenMenu,
    required this.child,
    super.key,
  });

  /// Set once the guide has been dismissed.
  static const String seenKey = "amped.mobile_menu_guide_seen";

  /// Opens the main menu, as the button under the guide would.
  final VoidCallback onOpenMenu;

  /// What has the menu button in it.
  final Widget child;

  @override
  State<MobileMenuGuide> createState() => _MobileMenuGuideState();
}

class _MobileMenuGuideState extends State<MobileMenuGuide> {
  final GlobalKey _anchor = GlobalKey(debugLabel: "main menu button");

  /// Whether the guide has yet to be dismissed.
  bool _due = false;

  /// Where the button's picture is in this widget, while it is in sight.
  Rect? _button;

  bool _watching = false;

  /// Whether the button was already scrolled to since it left the screen.
  bool _scrolledTo = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || (prefs.getBool(MobileMenuGuide.seenKey) ?? false)) return;
    setState(() => _due = true);
  }

  /// Looks for the button after this frame and each one that follows, as
  /// turning the screen, scrolling or a new skin can move it. This asks for
  /// no frames of its own.
  void _watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      if (!mounted || !_due) return;
      final button = _findButton();
      if (button != _button) setState(() => _button = button);
      _watch();
    });
  }

  Rect? _findButton() {
    final context = _anchor.currentContext;
    final box = context?.findRenderObject();
    final own = this.context.findRenderObject();
    if (context == null ||
        box is! RenderBox ||
        own is! RenderBox ||
        !box.attached ||
        !box.hasSize) {
      return null;
    }
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(own),
      Offset.zero & box.size,
    );
    final inSight = MediaQuery.paddingOf(this.context).deflateRect(
      Offset.zero & own.size,
    );
    if (inSight.contains(rect.center)) {
      _scrolledTo = false;
      return rect;
    }
    // Scrolled away: bring it back, once.
    if (!_scrolledTo && (ModalRoute.isCurrentOf(this.context) ?? true)) {
      _scrolledTo = true;
      unawaited(Scrollable.ensureVisible(context, alignment: 0.5));
    }
    return null;
  }

  void _dismiss() {
    if (!_due) return;
    setState(() {
      _due = false;
      _button = null;
    });
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool(MobileMenuGuide.seenKey, true),
      ),
    );
  }

  void _openMenu() {
    _dismiss();
    widget.onOpenMenu();
  }

  @override
  Widget build(BuildContext context) {
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (_due) _watch();
    final button = onTop ? _button : null;
    return PopScope(
      // Back closes the guide first.
      canPop: button == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && button != null) _dismiss();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // A screen reader gets only the guide while it is up.
          ExcludeSemantics(
            excluding: button != null,
            child: ClassicMenuButtonAnchor(
              anchorKey: _anchor,
              label: AppLocalizations.of(context).mobileMainMenuButton,
              child: widget.child,
            ),
          ),
          if (button != null)
            _Guide(button: button, onOpenMenu: _openMenu, onClose: _dismiss),
        ],
      ),
    );
  }
}

/// The dimmed screen with a ring around [button] and the words by it.
class _Guide extends StatelessWidget {
  const _Guide({
    required this.button,
    required this.onOpenMenu,
    required this.onClose,
  });

  final Rect button;
  final VoidCallback onOpenMenu;
  final VoidCallback onClose;

  /// The least size of what a finger has to hit.
  static const double _touchSize = 48;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final radius = max(16.0, button.longestSide / 2 + 8);
    final ring = Rect.fromCircle(center: button.center, radius: radius);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: text.mobileMenuGuideTitle,
      onDismiss: onClose,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            key: const ValueKey("menu-guide-scrim"),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onClose,
            // A drag mustn't reach what is underneath.
            onPanStart: (_) {},
            child: CustomPaint(
              painter: _SpotlightPainter(ring, theme.colorScheme.primary),
            ),
          ),
          CustomSingleChildLayout(
            delegate: _CalloutPlacement(
              ring: ring,
              padding: MediaQuery.paddingOf(context),
            ),
            child: Material(
              key: const ValueKey("menu-guide-callout"),
              color: theme.colorScheme.surfaceContainerHigh,
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Semantics(
                        sortKey: const OrdinalSortKey(0),
                        child: Text(
                          text.mobileMenuGuideMessage,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Semantics(
                        sortKey: const OrdinalSortKey(2),
                        child: TextButton(
                          onPressed: onClose,
                          child: Text(text.mobileMenuGuideDismiss),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Above the callout, so it can always be tapped.
          Positioned.fromRect(
            rect: Rect.fromCircle(
              center: button.center,
              radius: max(radius, _touchSize / 2),
            ),
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(1),
              button: true,
              label: text.mobileMainMenuButton,
              onTap: onOpenMenu,
              child: GestureDetector(
                key: const ValueKey("menu-guide-target"),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onOpenMenu,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dims everything but the inside of [ring], and draws it.
class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter(this.ring, this.color);

  final Rect ring;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(ring),
        Paint()..color = const Color(0xC0000000),
      )
      ..drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_SpotlightPainter oldDelegate) =>
      oldDelegate.ring != ring || oldDelegate.color != color;
}

/// Puts the callout under the ring, or over it when there is no room, and
/// keeps it clear of the screen's edges.
class _CalloutPlacement extends SingleChildLayoutDelegate {
  const _CalloutPlacement({required this.ring, required this.padding});

  final Rect ring;
  final EdgeInsets padding;

  static const double _margin = 12;
  static const double _maxWidth = 320;

  Rect _room(Size size) =>
      (padding + const EdgeInsets.all(_margin)).deflateRect(
        Offset.zero & size,
      );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = _room(constraints.biggest);
    return BoxConstraints(
      maxWidth: max(0, min(_maxWidth, room.width)),
      maxHeight: max(0, room.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = _room(size);
    double within(double value, double low, double high) =>
        max(low, min(value, high));
    final under = ring.bottom + _margin;
    final over = ring.top - _margin - childSize.height;
    return Offset(
      within(ring.left, room.left, room.right - childSize.width),
      within(
        under + childSize.height <= room.bottom || over < room.top
            ? under
            : over,
        room.top,
        room.bottom - childSize.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_CalloutPlacement oldDelegate) =>
      oldDelegate.ring != ring || oldDelegate.padding != padding;
}
