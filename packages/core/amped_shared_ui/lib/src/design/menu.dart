import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "icons.dart";
import "pressable.dart";

/// How a menu item stands to the document that is open.
enum StudioCheck { none, checked, changed }

/// One line of a menu.
class StudioMenuEntry<T> {
  const StudioMenuEntry({
    required this.value,
    required this.label,
    this.icon,
    this.iconData,
    this.check = StudioCheck.none,
    this.radio = false,
    this.enabled = true,
    this.danger = false,
  }) : separator = false,
       heading = false;

  const StudioMenuEntry.separator()
    : value = null,
      label = "",
      icon = null,
      iconData = null,
      check = StudioCheck.none,
      radio = false,
      enabled = true,
      danger = false,
      separator = true,
      heading = false;

  const StudioMenuEntry.heading(this.label)
    : value = null,
      icon = null,
      iconData = null,
      check = StudioCheck.none,
      radio = false,
      enabled = true,
      danger = false,
      separator = false,
      heading = true;

  final T? value;
  final String label;
  final StudioIcon? icon;

  /// A picture from an app's own icons, where [icon] has none for it.
  final IconData? iconData;
  final StudioCheck check;
  final bool radio;

  /// Whether it can be chosen: one that can't is dimmed and does nothing.
  final bool enabled;

  /// Whether choosing it destroys something.
  final bool danger;
  final bool separator;
  final bool heading;
}

/// A menu that hangs under what opens it: the box of its entries, which the
/// caller puts where it goes.
class StudioMenuBox<T> extends StatelessWidget {
  const StudioMenuBox({
    required this.entries,
    required this.onSelected,
    required this.onClose,
    this.attached = false,
    this.flared = false,
    this.attachWidth,
    this.joined = true,
    this.checkColumn = false,
    super.key,
  });

  final List<StudioMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final VoidCallback onClose;

  /// Whether the menu hangs from a button that is as wide as it: its top
  /// corners are square.
  final bool attached;

  /// Whether the menu hangs from a button at its right end that is narrower
  /// than it: its top edge runs on to the left of the button, and its
  /// top right corner is square.
  final bool flared;

  /// How wide the button is that a [flared] menu hangs from. The menu's top
  /// edge runs from its left corner to where the button's outline bends in.
  final ValueListenable<double>? attachWidth;

  /// Whether the menu's top is the color of the button's.
  final bool joined;

  /// Whether checks have a column of their own before the labels, and a
  /// checked entry looks no different otherwise: for a menu of things turned
  /// on and off, where most may be on at once.
  final bool checkColumn;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            FocusScope.of(context).nextFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            FocusScope.of(context).previousFocus(),
        const SingleActivator(LogicalKeyboardKey.tab): onClose,
      },
      child: FocusScope(
        autofocus: true,
        child: CustomPaint(
          foregroundPainter: flared
              ? _TopEdgePainter(
                  palette: context.amped,
                  attachWidth ?? ValueNotifier<double>(0),
                )
              : null,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(attached ? 0 : 12),
                topRight: Radius.circular(attached || flared ? 0 : 12),
                bottomLeft: const Radius.circular(9),
                bottomRight: const Radius.circular(9),
              ),
              border: Border(
                left: BorderSide(color: context.amped.accentSoft),
                right: BorderSide(color: context.amped.accentSoft),
                bottom: BorderSide(color: context.amped.accentSoft),
                top: attached || flared
                    ? BorderSide.none
                    : BorderSide(color: context.amped.accentSoft),
              ),
              gradient: joined
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.amped.menuOpen,
                        context.amped.dialog,
                        context.amped.dialog,
                      ],
                      stops: const [0, 0.05, 1],
                    )
                  : null,
              color: joined ? null : context.amped.dialog,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x80000000),
                  offset: Offset(0, 10),
                  blurRadius: 30,
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.maybeSizeOf(context)?.height == null
                    ? 480
                    : MediaQuery.sizeOf(context).height * 0.6,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final entry in entries)
                      if (entry.separator)
                        Container(
                          height: 1,
                          margin: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 6,
                          ),
                          color: context.amped.overlayLine,
                        )
                      else if (entry.heading)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 6, 9, 3),
                          child: Text(
                            entry.label,
                            style: AmpedText.rem(
                              0.75,
                              color: context.amped.muted,
                              weight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        _Item<T>(
                          entry: entry,
                          checkColumn: checkColumn,
                          onTap: entry.enabled
                              ? () => onSelected(entry.value as T)
                              : null,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu's top edge of a [StudioMenuBox.flared] menu: its left corner and
/// the line from it to where the outline of the button bends in.
class _TopEdgePainter extends CustomPainter {
  _TopEdgePainter(this.attach, {required this.palette})
    : super(repaint: attach);

  final AmpedPalette palette;

  final ValueListenable<double> attach;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = 14.5;
    final attachAt = size.width - attach.value;
    final end = attachAt - radius + 0.5;
    if (end <= 12.5) return;
    final center = Offset(end, 0.5 - radius);
    // The elbow's own corner, filled: the page shows through to its left.
    final fill = Path.combine(
      PathOperation.difference,
      Path()..addRect(Rect.fromLTRB(end, center.dy, attachAt + 0.5, 0.5)),
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    final line = Path()
      ..moveTo(0.5, 12.5)
      ..arcToPoint(const Offset(12.5, 0.5), radius: const Radius.circular(12))
      ..lineTo(end, 0.5)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        1.5707963267948966,
        -1.5707963267948966,
        false,
      );
    canvas
      ..drawPath(fill, Paint()..color = palette.menuOpen)
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = palette.accentSoft,
      );
  }

  @override
  bool shouldRepaint(_TopEdgePainter old) =>
      old.palette != palette || old.attach != attach;
}

class _Item<T> extends StatelessWidget {
  const _Item({
    required this.entry,
    required this.onTap,
    required this.checkColumn,
  });

  final bool checkColumn;

  final StudioMenuEntry<T> entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final checked = entry.check != StudioCheck.none;
    return Pressable(
      onPressed: onTap,
      semanticLabel: entry.label,
      toggled: entry.radio || checkColumn ? checked : null,
      builder: (context, state) {
        final marked = checked && !checkColumn;
        final color = entry.danger
            ? context.amped.bad
            : (marked ? context.amped.accentSoft : context.amped.text);
        return Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: onTap != null && (state.hovered || state.focused)
                  ? context.amped.controlHover
                  : (marked
                        ? context.amped.text.withValues(alpha: 0.08)
                        : null),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                if (checkColumn) ...[
                  SizedBox(
                    width: 16,
                    child: checked
                        ? StudioIconView(StudioIcon.check, color: color)
                        : null,
                  ),
                  const SizedBox(width: 8),
                ],
                if (entry.icon != null) ...[
                  StudioIconView(entry.icon!, color: color),
                  const SizedBox(width: 8),
                ] else if (entry.iconData != null) ...[
                  PlatformGlyph(entry.iconData, size: 16, color: color),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    entry.label,
                    overflow: TextOverflow.ellipsis,
                    style: AmpedText.button.copyWith(color: color),
                  ),
                ),
                if (marked) ...[
                  const SizedBox(width: 8),
                  StudioIconView(
                    StudioIcon.check,
                    color: color,
                    dash: entry.check == StudioCheck.changed ? "3 3" : null,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A button that opens a list under it, and runs on into the list.
class StudioDropdown<T> extends StatefulWidget {
  const StudioDropdown({
    required this.label,
    required this.entries,
    required this.onSelected,
    this.semanticLabel,
    this.leading,
    this.enabled = true,
    this.dense = false,
    super.key,
  });

  /// Whether it is lower, for a panel short of room.
  final bool dense;

  /// Whether it opens: one that doesn't is dimmed.
  final bool enabled;

  /// What the button says: the chosen entry.
  final String label;
  final List<StudioMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final String? semanticLabel;
  final StudioIcon? leading;

  @override
  State<StudioDropdown<T>> createState() => _StudioDropdownState<T>();
}

class _StudioDropdownState<T> extends State<StudioDropdown<T>> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final Object _group = Object();
  double _width = 0;

  void _open() {
    final box = context.findRenderObject();
    if (box is RenderBox) _width = box.size.width;
    setState(_portal.show);
  }

  void _close() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    final open = _portal.isShowing;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.bottomLeft,
          child: Align(
            alignment: Alignment.topLeft,
            child: TapRegion(
              groupId: _group,
              onTapOutside: (_) => _close(),
              child: SizedBox(
                width: _width,
                child: StudioMenuBox<T>(
                  entries: widget.entries,
                  attached: true,
                  onClose: _close,
                  onSelected: (value) {
                    _close();
                    widget.onSelected(value);
                  },
                ),
              ),
            ),
          ),
        ),
        child: TapRegion(
          groupId: _group,
          child: Pressable(
            onPressed: !widget.enabled ? null : (open ? _close : _open),
            semanticLabel: widget.semanticLabel ?? widget.label,
            builder: (context, state) => Opacity(
              opacity: state.enabled ? 1 : 0.45,
              child: Container(
                constraints: BoxConstraints(minHeight: widget.dense ? 28 : 36),
                padding: EdgeInsets.symmetric(
                  horizontal: widget.dense ? 10 : 14,
                  vertical: widget.dense ? 2 : 6,
                ),
                decoration: BoxDecoration(
                  color: open
                      ? context.amped.menuOpen
                      : (state.hovered
                            ? context.amped.controlHover
                            : context.amped.control),
                  border: Border(
                    top: BorderSide(
                      color: open || state.hovered
                          ? context.amped.accentSoft
                          : context.amped.controlLine,
                    ),
                    left: BorderSide(
                      color: open || state.hovered
                          ? context.amped.accentSoft
                          : context.amped.controlLine,
                    ),
                    right: BorderSide(
                      color: open || state.hovered
                          ? context.amped.accentSoft
                          : context.amped.controlLine,
                    ),
                    bottom: open
                        ? BorderSide.none
                        : BorderSide(
                            color: state.hovered
                                ? context.amped.accentSoft
                                : context.amped.controlLine,
                          ),
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: const Radius.circular(9),
                    bottom: Radius.circular(open ? 0 : 9),
                  ),
                ),
                child: Row(
                  children: [
                    if (widget.leading != null) ...[
                      StudioIconView(widget.leading!),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        widget.label,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: AmpedText.button.copyWith(
                          color: context.amped.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const StudioIconView(StudioIcon.chevronDown),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
