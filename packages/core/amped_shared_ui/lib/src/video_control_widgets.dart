import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

const Color _ink = Color(0xFFFFFFFF);
const Color _dim = Color(0xB3FFFFFF);
const TextStyle _text = TextStyle(
  color: _ink,
  fontSize: 13,
  fontWeight: FontWeight.w400,
  decoration: TextDecoration.none,
);

/// An icon button with a semantic [label]; greyed out and inert when not
/// [enabled].
class VideoButton extends StatelessWidget {
  const VideoButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 28,
    this.badge,
    this.enabled = true,
    this.mirrored = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final double size;

  final bool enabled;

  /// Whether the icon is flipped left to right (the [badge] is not).
  final bool mirrored;

  /// A short text over the icon.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          child: Opacity(
            opacity: enabled ? 1 : 0.35,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.flip(
                    flipX: mirrored,
                    child: PlatformGlyph(icon, color: _ink, size: size),
                  ),
                  if (badge != null)
                    Text(
                      badge!,
                      style: _text.copyWith(
                        fontSize: size * 0.32,
                        fontWeight: FontWeight.w700,
                      ),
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

/// One entry of the subtitle picker.
class TrackChoice extends StatelessWidget {
  const TrackChoice({
    required this.text,
    required this.selected,
    required this.onPressed,
    this.badge,
    super.key,
  });

  final String text;
  final bool selected;

  /// `null` when the entry cannot be chosen.
  final VoidCallback? onPressed;

  /// A small note under the text.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: MouseRegion(
          cursor: onPressed == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: selected
                      ? const PlatformGlyph(Icons.check, color: _ink, size: 16)
                      : null,
                ),
                Expanded(
                  child: Opacity(
                    opacity: onPressed == null ? 0.5 : 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: selected ? _text : _text.copyWith(color: _dim),
                        ),
                        if (badge != null)
                          Text(
                            badge!,
                            style: _text.copyWith(fontSize: 10, color: _dim),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
