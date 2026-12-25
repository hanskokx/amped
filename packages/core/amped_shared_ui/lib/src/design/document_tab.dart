import "package:amped_theme/amped_theme.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";

import "icons.dart";
import "pressable.dart";

/// An open document as a tab, as a browser has them: its title and a close
/// button, which shows a white dot while the work isn't saved.
class StudioDocumentTab extends StatefulWidget {
  const StudioDocumentTab({
    required this.title,
    required this.selected,
    required this.unsaved,
    required this.onSelect,
    required this.onClose,
    required this.closeLabel,
    this.italic = false,
    this.marked = false,
    this.mark,
    this.tooltips = const (null, null),
    super.key,
  });

  final String title;
  final bool selected;
  final bool unsaved;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  /// What a screen reader calls the close button.
  final String closeLabel;

  /// Whether the next document looked at takes this tab over.
  final bool italic;

  /// Whether the tab is picked beside the selected one.
  final bool marked;

  /// A mark before the close button, such as for errors.
  final Widget? mark;

  /// Wraps the close button, and the dot it shows while unsaved, to say what
  /// they are when pointed at.
  final (
    Widget Function(Widget child)? close,
    Widget Function(Widget child)? unsaved,
  )
  tooltips;

  @override
  State<StudioDocumentTab> createState() => _StudioDocumentTabState();
}

class _StudioDocumentTabState extends State<StudioDocumentTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: Listener(
      // The middle button closes, as in a browser.
      onPointerDown: (event) {
        if (event.buttons == kMiddleMouseButton) widget.onClose();
      },
      child: Pressable(
        onPressed: widget.onSelect,
        semanticLabel: widget.title,
        toggled: widget.selected,
        builder: (context, state) => Container(
          constraints: const BoxConstraints(minWidth: 110, maxWidth: 220),
          height: 34,
          margin: const EdgeInsets.only(right: 2),
          padding: const EdgeInsets.only(left: 12, right: 6),
          decoration: BoxDecoration(
            color: widget.selected
                ? context.amped.control
                : (_hovered ? context.amped.card : null),
            border: Border(
              bottom: BorderSide(
                color: widget.selected
                    ? context.amped.accent
                    : widget.marked
                    ? context.amped.hot
                    : const Color(0x00000000),
                width: 2,
              ),
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      AmpedText.rem(
                        0.88,
                        color: widget.selected
                            ? context.amped.text
                            : context.amped.muted,
                      ).copyWith(
                        fontStyle: widget.italic ? FontStyle.italic : null,
                      ),
                ),
              ),
              ?widget.mark,
              const SizedBox(width: 6),
              _Close(
                unsaved: widget.unsaved,
                lit: _hovered || widget.selected || state.focused,
                label: widget.closeLabel,
                tooltips: widget.tooltips,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The tab's close button: a dot while there's unsaved work, until the
/// pointer is over the button.
class _Close extends StatefulWidget {
  const _Close({
    required this.unsaved,
    required this.lit,
    required this.label,
    required this.tooltips,
    required this.onPressed,
  });

  final bool unsaved;
  final bool lit;
  final String label;
  final (
    Widget Function(Widget child)? close,
    Widget Function(Widget child)? unsaved,
  )
  tooltips;
  final VoidCallback onPressed;

  @override
  State<_Close> createState() => _CloseState();
}

class _CloseState extends State<_Close> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final dot = widget.unsaved && !_over;
    final (close, unsaved) = widget.tooltips;
    final button = MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Pressable(
        onPressed: widget.onPressed,
        semanticLabel: widget.label,
        builder: (context, state) => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: _over ? context.amped.line : null,
            borderRadius: BorderRadius.circular(5),
          ),
          alignment: Alignment.center,
          child: dot
              ? Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: context.amped.text,
                    shape: BoxShape.circle,
                  ),
                )
              : Opacity(
                  opacity: widget.lit || widget.unsaved ? 1 : 0,
                  child: StudioIconView(
                    StudioIcon.close,
                    size: 12,
                    color: context.amped.muted,
                  ),
                ),
        ),
      ),
    );
    final wrap = dot ? unsaved ?? close : close;
    return wrap == null ? button : wrap(button);
  }
}
