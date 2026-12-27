import "dart:ui" as ui;

/// How far the left and top of the sampled area are moved in, in the bitmap's
/// pixels. At 150% every
/// third row and column of the screen falls exactly between two of the
/// bitmap's, and rounding errors, which differ from one draw to the next, then
/// pick between them: equal tiles side by side came out a pixel apart. Too
/// little to change which pixel is picked anywhere else. The right and bottom
/// stay, so nothing outside the sprite is asked for.
const double _offTie = 1 / 64;

/// The crops of each skin bitmap that have been drawn, by their source rect.
final Expando<Map<ui.Rect, ui.Image>> _crops = Expando();

/// Draws the [src] crop of the skin bitmap [sheet] into [dst], showing nothing
/// of what lies around it in the bitmap. Use this, not
/// `Canvas.drawImageRect`, for a sprite.
///
/// A skin's bitmaps are sheets of sprites side by side, often with bright
/// guide lines between them. Where an edge of [dst] falls inside a screen
/// pixel, as at a 150% scale, Impeller samples a little outside [src] and
/// those neighbours show as seams. So each sprite is drawn from an image of
/// its own, which has nothing around it. Where a screen pixel falls between
/// two of the sprite's, the later one is always the one drawn.
///
/// The edges are not smoothed, which [paint] is set to here: of two sprites
/// meeting partway across a screen pixel, each would cover only part of it and
/// leave a line between them.
void drawSkinSprite(
  ui.Canvas canvas,
  ui.Image sheet,
  ui.Rect src,
  ui.Rect dst,
  ui.Paint paint,
) {
  final bounds = ui.Rect.fromLTWH(
    0,
    0,
    sheet.width.toDouble(),
    sheet.height.toDouble(),
  );
  // A skin's bitmap may be smaller than what is asked of it: what is there is
  // drawn, in its place in [dst].
  final inside = src.intersect(bounds);
  if (inside.width <= 0 || inside.height <= 0) return;
  final across = dst.width / src.width;
  final down = dst.height / src.height;
  final to = ui.Rect.fromLTRB(
    dst.left + (inside.left - src.left) * across,
    dst.top + (inside.top - src.top) * down,
    dst.right - (src.right - inside.right) * across,
    dst.bottom - (src.bottom - inside.bottom) * down,
  );
  // The whole pixels of the sheet that [inside] touches.
  final pixels = ui.Rect.fromLTRB(
    inside.left.floorToDouble(),
    inside.top.floorToDouble(),
    inside.right.ceilToDouble(),
    inside.bottom.ceilToDouble(),
  );
  final whole = pixels == bounds;
  final image = whole
      ? sheet
      : (_crops[sheet] ??= {})[pixels] ??= _crop(sheet, pixels);
  final from = whole ? inside : inside.shift(-pixels.topLeft);
  paint.isAntiAlias = false;
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTRB(
      from.left + _offTie,
      from.top + _offTie,
      from.right,
      from.bottom,
    ),
    to,
    paint,
  );
}

/// [pixels] of [sheet], copied exactly into an image of that size.
ui.Image _crop(ui.Image sheet, ui.Rect pixels) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    sheet,
    pixels,
    ui.Offset.zero & pixels.size,
    ui.Paint()
      ..filterQuality = ui.FilterQuality.none
      ..isAntiAlias = false,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    pixels.width.toInt(),
    pixels.height.toInt(),
  );
  picture.dispose();
  return image;
}
