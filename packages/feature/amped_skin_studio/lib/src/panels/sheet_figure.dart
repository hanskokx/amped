import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/sprite_label.dart";

/// A bitmap of a classic skin with its pieces outlined, and where each one is.
/// The picture is the starter skin's, which is Amped's own. Picking a piece, in
/// the list or on the picture, marks it in both.
class SheetFigure extends StatefulWidget {
  const SheetFigure({required this.sheet, super.key});

  /// The bitmap's name without the suffix (`cbuttons`).
  final String sheet;

  @override
  State<SheetFigure> createState() => _SheetFigureState();
}

class _SheetFigureState extends State<SheetFigure> {
  static final Map<String, Uint8List> _starter = classicStarterFiles();

  String? _picked;
  final Map<String, GlobalKey> _rows = {};

  void _pick(String? id) => setState(() => _picked = _picked == id ? null : id);

  /// Picks the piece at [point], in the bitmap's pixels, and brings its row
  /// into view. Where pieces overlap, the smallest one is meant.
  void _pickAt(List<ClassicSprite> sprites, Offset point) {
    ClassicSprite? hit;
    for (final s in sprites) {
      final rect = Rect.fromLTWH(
        s.x.toDouble(),
        s.y.toDouble(),
        s.w.toDouble(),
        s.h.toDouble(),
      );
      if (rect.contains(point) && (hit == null || s.w * s.h < hit.w * hit.h)) {
        hit = s;
      }
    }
    _pick(hit?.id);
    final row = _rows[_picked]?.currentContext;
    if (row == null) return;
    Scrollable.ensureVisible(
      row,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final sheet = classicSheet(widget.sheet);
    final bytes = _starter["${widget.sheet}.bmp"];
    if (sheet == null || bytes == null) return const SizedBox.shrink();
    final sprites = classicSpritesOf(widget.sheet);
    final muted = AmpedText.rem(0.75, color: context.amped.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            l10n.skinStudioSheetSize(widget.sheet, sheet.width, sheet.height),
            style: muted,
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              // Whole pixels, so that edges stay sharp.
              final scale = (constraints.maxWidth ~/ sheet.width)
                  .clamp(1, 3)
                  .toDouble();
              // A sheet wider than the panel is shrunk to fit it.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTapUp: (details) =>
                        _pickAt(sprites, details.localPosition / scale),
                    child: CustomPaint(
                      foregroundPainter: _OutlinePainter(
                        palette: context.amped,
                        sprites: sprites,
                        scale: scale,
                        picked: _picked,
                      ),
                      child: Image.memory(
                        bytes,
                        width: sheet.width * scale,
                        height: sheet.height * scale,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.none,
                        semanticLabel: l10n.skinStudioSheetPicture(
                          widget.sheet,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          for (final sprite in sprites)
            PlatformInkWell(
              key: _rows.putIfAbsent(sprite.id, GlobalKey.new),
              onTap: () => _pick(sprite.id),
              child: ColoredBox(
                color: _picked == sprite.id
                    ? context.amped.controlOn
                    : Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(spriteLabel(sprite.id), style: muted),
                    ),
                    Text(
                      l10n.skinStudioSpritePlace(
                        sprite.x,
                        sprite.y,
                        sprite.w,
                        sprite.h,
                      ),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter({
    required this.palette,
    required this.sprites,
    required this.scale,
    required this.picked,
  });

  final AmpedPalette palette;

  final List<ClassicSprite> sprites;
  final double scale;
  final String? picked;

  @override
  void paint(Canvas canvas, Size size) {
    Rect of(ClassicSprite s) => Rect.fromLTWH(
      s.x * scale,
      s.y * scale,
      s.w * scale,
      s.h * scale,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.accentSoft.withValues(alpha: 0.6);
    for (final sprite in sprites) {
      if (sprite.id != picked) canvas.drawRect(of(sprite), line);
    }
    for (final sprite in sprites) {
      if (sprite.id != picked) continue;
      canvas
        ..drawRect(
          of(sprite).inflate(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.black,
        )
        ..drawRect(
          of(sprite).inflate(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white,
        );
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.palette != palette || old.picked != picked || old.scale != scale;
}

/// The text of a guide cut at its `{sheet:name}` lines: each part is Markdown
/// or the name of a bitmap to show.
List<({String? markdown, String? sheet})> guideParts(String markdown) {
  final parts = <({String? markdown, String? sheet})>[];
  var from = 0;
  for (final match in RegExp(
    r"^\{sheet:([a-z_]+)\}$",
    multiLine: true,
  ).allMatches(markdown)) {
    parts
      ..add((markdown: markdown.substring(from, match.start), sheet: null))
      ..add((markdown: null, sheet: match[1]));
    from = match.end;
  }
  if (from < markdown.length) {
    parts.add((markdown: markdown.substring(from), sheet: null));
  }
  return parts;
}
