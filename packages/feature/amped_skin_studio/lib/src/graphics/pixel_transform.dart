import "dart:math";
import "dart:typed_data";

import "package:flutter/painting.dart" show Offset, Rect;

import "bitmap_document.dart";
import "layer_art.dart";
import "paint_state.dart";
import "selection.dart";

/// Picked pixels being moved, stretched or turned. They are drawn afresh from
/// how they were each time, so that nothing is lost on the way.
class PixelTransform {
  /// The pixels [selection] picks on [document]'s active layer; null where it
  /// picks none or the layer cannot be changed.
  static PixelTransform? of(
    BitmapDocument document,
    PixelSelection selection, {
    required int erased,
  }) {
    final bounds = selection.bounds;
    if (bounds == null || document.locked || document.art != null) return null;
    final patch = document.copy(bounds, coverage: selection.coverage);
    if (patch == null) return null;
    PixelPatch? partner;
    if (document.linkedPair) {
      document.onPartner(
        () => partner = document.copy(bounds, coverage: selection.coverage),
      );
    }
    // A linked vector mask goes along when all the layer holds is picked.
    final layer = document.layers[document.active];
    final vector = layer.vector;
    final all =
        vector != null &&
        vector.linked &&
        !document.editingMask &&
        Iterable<int>.generate(layer.pixels.length).every(
          (i) => layer.pixels[i] >>> 24 == 0 || selection.mask[i] != 0,
        );
    final transform = PixelTransform._(
      document,
      selection,
      bounds,
      patch,
      partner,
      all ? vector.path : null,
      erased,
      ShapeArt.box(
        ShapeKind.rectangle,
        Rect.fromLTWH(
          bounds.left.toDouble(),
          bounds.top.toDouble(),
          bounds.width.toDouble(),
          bounds.height.toDouble(),
        ),
        stroke: 1,
      ),
    );
    transform.revision = document.revision;
    return transform;
  }

  PixelTransform._(
    this.document,
    this.source,
    this.from,
    this.patch,
    this.partner,
    this.path,
    this.erased,
    this.frame,
  );

  final BitmapDocument document;
  final PixelSelection source;
  final PixelRect from;
  final PixelPatch patch;

  /// What is linked to the [patch], and moves with it.
  final PixelPatch? partner;

  /// The linked vector mask's path as it was, to move with the [patch].
  final VectorPath? path;

  /// What is left where the pixels were taken from.
  final int erased;

  /// The box around the pixels as they are now.
  ShapeArt frame;

  /// Whether anything was drawn: one step to undo.
  bool started = false;

  /// The document's revision as this left it. Any other means the picture was
  /// changed from elsewhere, and there is nothing to draw afresh from.
  late int revision = document.revision;

  bool get stale => revision != document.revision;

  /// Draws the pixels within [to], and says which they now are.
  PixelSelection? apply(ShapeArt to) {
    frame = to;
    if (started) {
      document.revertStep();
    } else {
      document.beginStep();
      started = true;
    }
    final picked = _draw(to, patch, erased);
    if (partner case final partner?) {
      document.onPartner(
        // What pixels leave is clear. What a mask leaves shows, or where all
        // of it moved, is as its corner was.
        () => _draw(
          to,
          partner,
          !document.editingMask
              ? 0
              : from.width == document.width && from.height == document.height
              ? partner.pixels.first
              : 0xFFFFFFFF,
        ),
      );
    }
    if (path case final path?) {
      document.setVectorPath(path.mapped((p) => _mapped(to, p)));
    }
    revision = document.revision;
    return picked == null
        ? null
        : PixelSelection.masked(document.width, document.height, picked);
  }

  // Where the point [p] of what was picked is once it is framed by [to].
  Offset _mapped(ShapeArt to, Offset p) {
    final box = to.box;
    final level = Offset(
      ((p.dx - from.left) / from.width - 0.5) * box.width,
      ((p.dy - from.top) / from.height - 0.5) * box.height,
    );
    final c = cos(to.angle), s = sin(to.angle);
    return to.center +
        Offset(level.dx * c - level.dy * s, level.dx * s + level.dy * c);
  }

  // Takes what was picked away and lays [patch] where [to] has it; how far
  // each pixel is now picked, or null when none is.
  Uint8List? _draw(ShapeArt to, PixelPatch patch, int erased) {
    document.erase(source, erased);
    final box = frame.box;
    final picked = Uint8List(document.width * document.height);
    final c = cos(-frame.angle), s = sin(-frame.angle);
    final around = frame.bounds;
    final top = max(0, around.top.floor() - 1),
        bottom = min(document.height, around.bottom.ceil() + 1);
    final left = max(0, around.left.floor() - 1),
        right = min(document.width, around.right.ceil() + 1);
    var any = false;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final at = Offset(x + 0.5, y + 0.5) - frame.center;
        final level = Offset(at.dx * c - at.dy * s, at.dx * s + at.dy * c);
        final u = level.dx / box.width + 0.5, v = level.dy / box.height + 0.5;
        if (u < 0 || u >= 1 || v < 0 || v >= 1) continue;
        final px = (u * patch.width).floor(), py = (v * patch.height).floor();
        final i = py * patch.width + px;
        final coverage = patch.mask?[i] ?? 255;
        if (coverage == 0) continue;
        picked[y * document.width + x] = coverage;
        any = true;
        // See-through pixels leave what they are moved over.
        if (patch.pixels[i] >>> 24 != 0) {
          document.setPixel(
            x,
            y,
            BitmapDocument.weigh(
              document.layerPixel(x, y),
              patch.pixels[i],
              coverage,
            ),
          );
        }
      }
    }
    return any ? picked : null;
  }
}
