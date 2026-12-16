import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";

import "../model/session.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "pressable.dart";
import "scope.dart";

/// The open documents as tabs, as a browser has them: the name of the preset
/// and a close button, which shows a white dot while the work isn't saved.
class StudioTabBar extends StatelessWidget {
  const StudioTabBar({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AmpedColors.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, session) in controller.sessions.indexed)
              _Tab(
                key: ObjectKey(session),
                session: session,
                selected: i == controller.activeIndex,
                onSelect: () => controller.select(i),
                onClose: () => controller.close(session),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.session,
    required this.selected,
    required this.onSelect,
    required this.onClose,
    super.key,
  });

  final StudioSession session;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final document = widget.session.document;
    return ListenableBuilder(
      listenable: document,
      builder: (context, _) => MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Listener(
          // The middle button closes, as in a browser.
          onPointerDown: (event) {
            if (event.buttons == kMiddleMouseButton) widget.onClose();
          },
          child: Pressable(
            onPressed: widget.onSelect,
            semanticLabel: document.title,
            toggled: widget.selected,
            builder: (context, state) => Container(
              constraints: const BoxConstraints(minWidth: 110, maxWidth: 220),
              height: 34,
              margin: const EdgeInsets.only(right: 2),
              padding: const EdgeInsets.only(left: 12, right: 6),
              decoration: BoxDecoration(
                color: widget.selected
                    ? AmpedColors.control
                    : (_hovered ? AmpedColors.card : null),
                border: Border(
                  bottom: BorderSide(
                    color: widget.selected
                        ? AmpedColors.accent
                        : const Color(0x00000000),
                    width: 2,
                  ),
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(9),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      document.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpedText.rem(
                        0.88,
                        color: widget.selected
                            ? AmpedColors.text
                            : AmpedColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _Close(
                    unsaved: document.unsaved,
                    lit: _hovered || widget.selected || state.focused,
                    onPressed: widget.onClose,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tab's close button: a dot while there's unsaved work, until the
/// pointer is over the button.
class _Close extends StatefulWidget {
  const _Close({
    required this.unsaved,
    required this.lit,
    required this.onPressed,
  });

  final bool unsaved;
  final bool lit;
  final VoidCallback onPressed;

  @override
  State<_Close> createState() => _CloseState();
}

class _CloseState extends State<_Close> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final dot = widget.unsaved && !_over;
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Pressable(
        onPressed: widget.onPressed,
        semanticLabel: "Close the tab",
        builder: (context, state) => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: _over ? AmpedColors.line : null,
            borderRadius: BorderRadius.circular(5),
          ),
          alignment: Alignment.center,
          child: dot
              ? Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFFFFF),
                    shape: BoxShape.circle,
                  ),
                )
              : Opacity(
                  opacity: widget.lit || widget.unsaved ? 1 : 0,
                  child: const StudioIconView(
                    StudioIcon.close,
                    size: 12,
                    color: AmpedColors.muted,
                  ),
                ),
        ),
      ),
    );
  }
}
