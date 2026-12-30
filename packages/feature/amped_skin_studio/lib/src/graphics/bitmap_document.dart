import "dart:math";
import "dart:typed_data";
import "dart:ui" show Offset, Rect;

import "package:amped_classic_skin/amped_classic_skin.dart" show decodeBmp;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter/foundation.dart";
import "package:image/image.dart" as img;

import "edited_file.dart";
import "layer_art.dart";
import "layer_mask.dart";
import "layer_picks.dart";
import "layer_style.dart";
import "paint_state.dart";
import "selection.dart";
import "vector_path.dart";

export "layer_mask.dart";
export "vector_path.dart";

/// A rectangle of pixels, in pixels of the bitmap.
class PixelRect {
  const PixelRect(this.left, this.top, this.width, this.height);

  /// The rectangle whose corners are the two pixels, both included.
  factory PixelRect.between(int x1, int y1, int x2, int y2) => PixelRect(
    min(x1, x2),
    min(y1, y2),
    (x1 - x2).abs() + 1,
    (y1 - y2).abs() + 1,
  );

  final int left;
  final int top;
  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is PixelRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);
}

/// What was copied from a picture, to be pasted again.
sealed class Copied {
  const Copied();
}

/// Layers copied whole, with the groups that were copied with them.
class CopiedLayers extends Copied {
  const CopiedLayers(this.layers, this.width, this.height);

  /// From the bottom; a group of a layer here is one copied as a whole.
  final List<BitmapLayer> layers;

  /// The size of the picture they were in.
  final int width;
  final int height;
}

/// Pixels cut out of a bitmap, to be pasted again.
class PixelPatch extends Copied {
  const PixelPatch(this.width, this.height, this.pixels, [this.mask]);

  final int width;
  final int height;
  final Uint32List pixels;

  /// Which of the [pixels] were cut out; null for all of them.
  final Uint8List? mask;
}

/// How a layer's colors mix with those under it.
enum LayerBlend {
  normal,
  multiply,
  screen,
  overlay,
  darken,
  lighten;

  /// The channel seen where [top] is over [under], both from 0 to 255.
  int mix(int top, int under) => switch (this) {
    normal => top,
    multiply => top * under ~/ 255,
    screen => 255 - (255 - top) * (255 - under) ~/ 255,
    overlay =>
      under < 128
          ? 2 * top * under ~/ 255
          : 255 - 2 * (255 - top) * (255 - under) ~/ 255,
    darken => top < under ? top : under,
    lighten => top > under ? top : under,
  };
}

/// A group of layers, hidden and faded together, which may be inside another.
/// Its members, those of the groups inside it too, are next to each other.
@immutable
class LayerGroup {
  const LayerGroup(
    this.id, {
    required this.name,
    this.visible = true,
    this.opacity = 1,
    this.parent,
    this.mask,
    this.vector,
  });

  final int id;
  final String name;
  final bool visible;
  final double opacity;

  /// The group this one is in; null for none.
  final LayerGroup? parent;

  /// What hides parts of the group as a whole.
  final LayerMask? mask;
  final VectorMask? vector;

  /// The groups from the outermost down to this one.
  List<LayerGroup> get path => [...?parent?.path, this];

  /// How [groups] nest, as one: each the parent of the next. Null for none.
  static LayerGroup? nest(Iterable<LayerGroup> groups) {
    LayerGroup? inner;
    for (final group in groups) {
      inner = LayerGroup(
        group.id,
        name: group.name,
        visible: group.visible,
        opacity: group.opacity,
        parent: inner,
        mask: group.mask,
        vector: group.vector,
      );
    }
    return inner;
  }

  LayerGroup copyWith({
    String? name,
    bool? visible,
    double? opacity,
    LayerMask? mask,
    bool dropMask = false,
    VectorMask? vector,
    bool dropVector = false,
  }) => LayerGroup(
    id,
    name: name ?? this.name,
    visible: visible ?? this.visible,
    opacity: opacity ?? this.opacity,
    parent: parent,
    mask: dropMask ? null : mask ?? this.mask,
    vector: dropVector ? null : vector ?? this.vector,
  );
}

/// The groups a layer is in, the outermost first.
List<LayerGroup> groupsOf(BitmapLayer layer) => layer.group?.path ?? const [];

/// How many groups from the outermost [a] and [b] have in common.
int sharedGroups(List<LayerGroup> a, List<LayerGroup> b) {
  var shared = 0;
  while (shared < a.length &&
      shared < b.length &&
      a[shared].id == b[shared].id) {
    shared++;
  }
  return shared;
}

/// One layer of a [BitmapDocument].
@immutable
class BitmapLayer {
  const BitmapLayer(
    this.pixels, {
    this.name = "",
    this.visible = true,
    this.opacity = 1,
    this.art,
    this.mask,
    this.vector,
    this.clipped = false,
    this.group,
    this.locked = false,
    this.blend = LayerBlend.normal,
    this.style,
    this.windowArt = false,
  });

  /// Whether the studio writes it, from the art drawn across the windows.
  final bool windowArt;

  final Uint32List pixels;

  /// Empty for a layer the person has not named.
  final String name;
  final bool visible;
  final double opacity;

  /// What the [pixels] are drawn from, on a layer that can still be changed as
  /// a shape or gradient; null on one of plain pixels.
  final LayerArt? art;

  /// What hides parts of the layer; null for a layer without a mask.
  final LayerMask? mask;

  /// A drawing that hides what is outside it; null for none.
  final VectorMask? vector;

  /// Whether it shows only where the layer it is clipped to does.
  final bool clipped;

  final LayerGroup? group;

  /// Whether the layer is kept from being drawn on, moved or deleted.
  final bool locked;

  final LayerBlend blend;

  /// The effects drawn round and on it; null for none.
  final LayerStyle? style;

  BitmapLayer copyWith({
    Uint32List? pixels,
    String? name,
    bool? locked,
    bool? visible,
    double? opacity,
    LayerMask? mask,
    bool dropMask = false,
    VectorMask? vector,
    bool dropVector = false,
    bool? clipped,
    LayerGroup? group,
    bool ungrouped = false,
    LayerArt? art,
    bool dropArt = false,
    LayerBlend? blend,
    LayerStyle? style,
    bool dropStyle = false,
  }) => BitmapLayer(
    pixels ?? this.pixels,
    name: name ?? this.name,
    locked: locked ?? this.locked,
    visible: visible ?? this.visible,
    opacity: opacity ?? this.opacity,
    art: dropArt ? null : art ?? this.art,
    mask: dropMask ? null : mask ?? this.mask,
    vector: dropVector ? null : vector ?? this.vector,
    clipped: clipped ?? this.clipped,
    group: ungrouped ? null : group ?? this.group,
    blend: blend ?? this.blend,
    style: dropStyle ? null : style ?? this.style,
    windowArt: windowArt,
  );
}

/// A group being moved: the layers as they were before, so that what goes past
/// the edge comes back.
class GroupMove {
  GroupMove._(
    this.document,
    this.id,
    this._members,
    this._before,
    this.revision,
  );

  final BitmapDocument document;

  /// The group moved; null where it is layers picked together.
  final int? id;

  /// Where the layers moved are.
  final Set<int> _members;
  Set<int> get members => _members;
  final List<BitmapLayer> _before;

  /// How far it has been moved in all.
  (int, int) by = (0, 0);

  /// The document's revision as this left it. Any other means the picture was
  /// changed from elsewhere, and there is nothing to move afresh from.
  int revision;

  /// Whether the drag under way has made its step to undo.
  bool stepped = false;
}

/// The pixels [by] further on in a canvas of another size, [blank] where
/// nothing comes to.
Uint32List _shifted(
  Uint32List pixels,
  (int, int) from,
  (int, int) to,
  (int, int) by,
  int blank,
) {
  final (oldWidth, oldHeight) = from;
  final (width, height) = to;
  final (dx, dy) = by;
  final out = Uint32List(width * height)..fillRange(0, width * height, blank);
  final left = max(0, -dx), right = min(oldWidth, width - dx);
  if (right <= left) return out;
  for (var y = max(0, -dy); y < min(oldHeight, height - dy); y++) {
    final at = (y + dy) * width + left + dx;
    out.setRange(at, at + right - left, pixels, y * oldWidth + left);
  }
  return out;
}

/// The picture as it was before a step.
typedef _Step = ({
  List<BitmapLayer> layers,
  int active,
  int width,
  int height,
  (int, int) origin,
  VectorPath? workPath,
  List<Uint32List> picked,
});

/// A skin's bitmap as pixels that can be drawn on, with undo and redo.
///
/// A pixel is `0xAARRGGBB`. A `.bmp` has no transparency, so its pixels are
/// always opaque; a `.png` keeps its alpha. Changes are grouped into steps:
/// [beginStep] starts one, and all that is drawn until the next is undone at
/// once.
///
/// The picture can have layers, drawn over each other from the first up.
/// Drawing changes the [active] one; [pixel] and [encode] give what is seen.
class BitmapDocument implements EditedFile {
  BitmapDocument._(this._width, this._height, Uint32List pixels, this.isPng)
    : _layers = [BitmapLayer(pixels)];

  /// The layers picked together and the one being renamed.
  final LayerPicks picks = LayerPicks();

  /// A bitmap of [width] by [height] pixels of [color].
  factory BitmapDocument.filled(
    int width,
    int height,
    int color, {
    bool isPng = false,
  }) => BitmapDocument._(
    width,
    height,
    Uint32List(width * height)..fillRange(0, width * height, color),
    isPng,
  );

  /// A picture of straight RGBA bytes, four a pixel, that keeps its alpha.
  factory BitmapDocument.fromRgba(int width, int height, Uint8List rgba) =>
      BitmapDocument._(
        width,
        height,
        Uint32List.fromList([
          for (var i = 0; i < width * height * 4; i += 4)
            (rgba[i + 3] << 24) |
                (rgba[i] << 16) |
                (rgba[i + 1] << 8) |
                rgba[i + 2],
        ]),
        true,
      );

  /// The pixels as straight RGBA bytes, four a pixel.
  Uint8List toRgba() => _rgba(_composite);

  Uint8List _rgba(Uint32List pixels) {
    final out = Uint8List(width * height * 4);
    for (var i = 0; i < pixels.length; i++) {
      final c = pixels[i];
      out[i * 4] = (c >> 16) & 0xFF;
      out[i * 4 + 1] = (c >> 8) & 0xFF;
      out[i * 4 + 2] = c & 0xFF;
      out[i * 4 + 3] = (c >> 24) & 0xFF;
    }
    return out;
  }

  /// A separate copy of the picture, with no steps to undo.
  BitmapDocument clone() => BitmapDocument._(
    width,
    height,
    Uint32List.fromList(_composite),
    isPng,
  );

  /// A separate copy with its layers, with no steps to undo.
  BitmapDocument duplicate() =>
      BitmapDocument._(width, height, _layers.first.pixels, isPng)
        // The lists are never changed in place, so the copy may share them.
        .._layers = List.of(_layers)
        .._active = _active
        .._workPath = _workPath;

  /// How many steps can be undone.
  static const int undoLimit = 100;

  /// Larger bitmaps are not edited; no skin bitmap comes near this.
  static const int maxPixels = 4096 * 4096;

  int get width => _width;
  int get height => _height;
  int _width;
  int _height;

  /// Where the first pixel the picture was opened with is now: it moves as the
  /// canvas is resized, and back with undo.
  (int, int) get origin => _origin;
  (int, int) _origin = (0, 0);

  /// Whether the file is a `.png`, which keeps transparency.
  final bool isPng;

  // Never changed in place: a step copies the list and the pixels it draws on,
  // so the steps before keep theirs.
  List<BitmapLayer> _layers;
  int _active = 0;
  final List<_Step> _undo = [];
  final List<_Step> _redo = [];

  _Step get _now => (
    layers: _layers,
    active: _active,
    width: _width,
    height: _height,
    origin: _origin,
    workPath: _workPath,
    picked: [...picks.picked],
  );

  // What is drawn on: the active layer's pixels, or a mask.
  Uint32List get _pixels => _editedMask?.pixels ?? _layers[_active].pixels;

  bool _onMask = false;

  // The group whose mask is drawn on, by id; null for the active layer's.
  int? _maskGroup;

  LayerMask? get _editedMask => !_onMask
      ? null
      : _maskGroup == null
      ? _layers[_active].mask
      : groupById(_maskGroup!)?.mask;

  /// Whether drawing changes a mask rather than the layer's pixels.
  bool get editingMask => _editedMask != null;

  /// The group whose mask is drawn on; null when it is not a group's.
  int? get editingGroupMask => editingMask ? _maskGroup : null;

  set editingMask(bool value) {
    _onVector = false;
    _onMask = value;
    _maskGroup = null;
    _viewFollows();
    _revision++;
  }

  // Draws on pixels and the work path again.
  void _leaveMask() {
    _onMask = false;
    _onVector = false;
    _viewFollows();
  }

  // A mask is looked at alone only while it is drawn on.
  void _viewFollows() {
    if (!editingMask && picks.view == MaskView.mask) {
      picks.view = MaskView.picture;
    }
  }

  /// Draws on the mask of the group [id] from now on.
  void editGroupMask(int id) {
    _onVector = false;
    _onMask = true;
    _maskGroup = id;
    _revision++;
  }

  LayerGroup? groupById(int id) =>
      _layers.expand(groupsOf).where((group) => group.id == id).firstOrNull;

  /// The layers, the bottom one first.
  List<BitmapLayer> get layers => List.unmodifiable(_layers);

  /// The layer drawn on.
  int get active => _active;

  set active(int index) {
    if (index < 0 || index >= _layers.length || index == _active) return;
    _active = index;
    if (_onMask || _onVector) _revision++;
    _leaveMask();
  }

  /// Whether the active layer is locked.
  bool get locked => _layers[_active].locked;

  /// Whether what is drawn on has a linked partner: the active layer's mask
  /// for its pixels, or its pixels for its mask.
  bool get linkedPair =>
      editingGroupMask == null && (_layers[_active].mask?.linked ?? false);

  /// Draws on the linked partner of what is drawn on while [run] runs.
  void onPartner(VoidCallback run) {
    final (onMask, group) = (_onMask, _maskGroup);
    _onMask = !editingMask;
    _maskGroup = null;
    run();
    _onMask = onMask;
    _maskGroup = group;
  }

  /// Looks at the active mask as [view] says.
  MaskView get maskView => picks.view;

  set maskView(MaskView view) {
    if (view == picks.view) return;
    _revision++;
    picks.view = view;
  }

  /// What the drawing surface shows at the pixel.
  int shown(int x, int y) {
    final i = y * width + x;
    final mask = _editedMask ?? _layers[_active].mask;
    switch (picks.view) {
      case MaskView.picture:
        return pixel(x, y);
      case MaskView.mask:
        return mask?.pixels[i] ?? pixel(x, y);
      case MaskView.overlay:
        if (mask == null) return pixel(x, y);
        final hidden = (255 - (mask.pixels[i] & 0xFF)) / 255;
        return _over(0xFFFF0000, hidden * 0.5, pixel(x, y));
    }
  }

  /// Whether there is more here than the flat picture.
  bool get layered => canFlatten || _workPath != null;

  /// Whether there is anything to join into one layer.
  bool get canFlatten {
    final BitmapLayer(
      :visible,
      :opacity,
      :art,
      :mask,
      :vector,
      :clipped,
      :group,
      :blend,
      :style,
    ) = _layers[0];
    return _layers.length > 1 ||
        !visible ||
        opacity < 1 ||
        art != null ||
        mask != null ||
        vector != null ||
        clipped ||
        group != null ||
        blend != LayerBlend.normal ||
        style != null;
  }

  /// Changes whenever the pixels do, so a view can tell.
  int get revision => _revision;
  int _revision = 0;

  /// The bitmap in [bytes], a `.bmp` or a `.png` by [path]; null for another
  /// kind of file or one that cannot be read.
  static BitmapDocument? decode(String path, Uint8List bytes) {
    final lower = path.toLowerCase();
    final png = lower.endsWith(".png");
    if (!png && !lower.endsWith(".bmp")) return null;
    try {
      // Skins' bitmaps are often run-length encoded, which only the player's
      // own decoder reads.
      if (!png) {
        final size = imageSizeOf(bytes);
        if (size == null || size.$1 * size.$2 > maxPixels) return null;
        final bmp = decodeBmp(bytes);
        return BitmapDocument._(
          bmp.width,
          bmp.height,
          _argb(bmp.rgba, opaque: true),
          false,
        );
      }
      final image = img.decodePng(bytes);
      if (image == null || image.width * image.height > maxPixels) return null;
      final rgba = image.convert(format: img.Format.uint8, numChannels: 4);
      return BitmapDocument._(
        image.width,
        image.height,
        _argb(rgba.getBytes(order: img.ChannelOrder.rgba), opaque: false),
        true,
      );
    } on Object {
      // The decoder throws on a damaged file.
      return null;
    }
  }

  static Uint32List _argb(Uint8List rgba, {required bool opaque}) {
    final pixels = Uint32List(rgba.length ~/ 4);
    for (var i = 0; i < pixels.length; i++) {
      final at = i * 4;
      pixels[i] =
          ((opaque ? 0xFF : rgba[at + 3]) << 24) |
          (rgba[at] << 16) |
          (rgba[at + 1] << 8) |
          rgba[at + 2];
    }
    return pixels;
  }

  @override
  /// The file's bytes: a plain 24-bit `.bmp`, which every player reads, or a
  /// `.png` with its transparency.
  Uint8List encode() {
    final image = img.Image(
      width: width,
      height: height,
      numChannels: isPng ? 4 : 3,
    );
    final pixels = _composite;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final c = pixels[y * width + x];
        image.setPixelRgba(
          x,
          y,
          (c >> 16) & 0xFF,
          (c >> 8) & 0xFF,
          c & 0xFF,
          (c >> 24) & 0xFF,
        );
      }
    }
    return isPng ? img.encodePng(image) : _bmp(image);
  }

  static Uint8List _bmp(img.Image image) {
    final stride = (image.width * 3 + 3) & ~3;
    final size = 54 + stride * image.height;
    final bytes = Uint8List(size);
    ByteData.sublistView(bytes)
      ..setUint8(0, 0x42)
      ..setUint8(1, 0x4D)
      ..setUint32(2, size, Endian.little)
      ..setUint32(10, 54, Endian.little)
      ..setUint32(14, 40, Endian.little)
      ..setInt32(18, image.width, Endian.little)
      ..setInt32(22, image.height, Endian.little)
      ..setUint16(26, 1, Endian.little)
      ..setUint16(28, 24, Endian.little)
      ..setUint32(34, stride * image.height, Endian.little);
    for (final p in image) {
      // Rows go from the bottom up.
      final at = 54 + (image.height - 1 - p.y) * stride + p.x * 3;
      bytes[at] = p.b.toInt();
      bytes[at + 1] = p.g.toInt();
      bytes[at + 2] = p.r.toInt();
    }
    return bytes;
  }

  /// What is seen with the layers over [backdrop], a picture of this size.
  Uint32List over(Uint32List backdrop) {
    final out = Uint32List.fromList(backdrop);
    _compose(0, _layers.length, 0, out);
    return out;
  }

  /// Whether every layer mixes with those under it in a way that is a straight
  /// line from black to white.
  bool get mixesEvenly => _layers.every(
    (l) =>
        l.style == null &&
        (l.blend == LayerBlend.normal ||
            l.blend == LayerBlend.multiply ||
            l.blend == LayerBlend.screen),
  );

  /// What is seen without the layer of window art.
  Uint32List get beneathWindowArt {
    if (!_layers.any((l) => l.windowArt)) return _composite;
    final own = [
      for (final layer in _layers)
        if (!layer.windowArt) layer,
    ];
    final out = own.length == 1 && own.single.opacity == 1
        ? own.single.pixels
        : Uint32List(width * height);
    if (!identical(out, own.first.pixels)) {
      final all = _layers;
      _layers = own;
      _compose(0, own.length, 0, out);
      _layers = all;
      if (!isPng) _blacken(out);
    }
    return out;
  }

  /// Puts [pixels] on top as the layer of window art, in place of the one
  /// there was; null takes it away. It is no step to undo, and the
  /// steps before keep it too, as the art they were made under is still drawn.
  void setWindowArt(Uint32List? pixels) {
    final layer = pixels == null
        ? null
        : BitmapLayer(pixels, locked: true, windowArt: true);
    final had = _layers.any((l) => l.windowArt);
    if (layer == null && !had) return;
    List<BitmapLayer> withArt(List<BitmapLayer> layers) => [
      for (final l in layers)
        if (!l.windowArt) l,
      ?layer,
    ];
    final onArt = _layers[_active].windowArt;
    _layers = withArt(_layers);
    if (onArt || _active >= _layers.length) _active = 0;
    for (final steps in [_undo, _redo]) {
      for (var i = 0; i < steps.length; i++) {
        final step = steps[i];
        final layers = withArt(step.layers);
        steps[i] = (
          layers: layers,
          active: min(step.active, layers.length - 1),
          width: step.width,
          height: step.height,
          origin: step.origin,
          workPath: step.workPath,
          picked: step.picked,
        );
      }
    }
    _leaveMask();
    _revision++;
  }

  bool contains(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  int pixel(int x, int y) => _composite[y * width + x];

  Uint32List? _seen;
  int _seenAt = -1;

  // What is seen: the layers over each other. A bitmap without transparency
  // shows black where nothing covers it.
  Uint32List get _composite {
    final bottom = _layers.first;
    if (!layered) return bottom.pixels;
    if (_seenAt == _revision && _seen != null) return _seen!;
    final out = Uint32List(width * height);
    _compose(0, _layers.length, 0, out);
    if (!isPng) _blacken(out);
    _seenAt = _revision;
    return _seen = out;
  }

  // Lays the layers from [start] up to [end], which share their [depth]
  // outermost groups, onto [out].
  void _compose(int start, int end, int depth, Uint32List out) {
    for (var i = start; i < end; i++) {
      final groups = groupsOf(_layers[i]);
      if (groups.length <= depth) {
        final layer = _layers[i];
        var next = i + 1;
        while (!layer.clipped &&
            next < end &&
            _layers[next].clipped &&
            groupsOf(_layers[next]).length <= depth) {
          next++;
        }
        _lay(
          next == i + 1
              ? layer
              : layer.copyWith(
                  pixels: _holding(layer, _layers.sublist(i + 1, next)),
                ),
          out,
        );
        i = next - 1;
        continue;
      }
      final group = groups[depth];
      var next = i + 1;
      while (next < end) {
        final other = groupsOf(_layers[next]);
        if (other.length <= depth || other[depth].id != group.id) break;
        next++;
      }
      if (group.visible) {
        final shows = _shows(group.mask, group.vector);
        if (group.opacity >= 1 && shows == null) {
          _compose(i, next, depth + 1, out);
        } else {
          // Faded or masked as one: mixed between what is under and the group
          // on it.
          final onto = Uint32List.fromList(out);
          _compose(i, next, depth + 1, onto);
          for (var p = 0; p < out.length; p++) {
            final amount = shows == null
                ? group.opacity
                : group.opacity * shows[p] / 255;
            out[p] = _between(out[p], onto[p], amount);
          }
        }
      }
      i = next - 1;
    }
  }

  // The pixels of [base] with the layers [clipped] to it on them: their
  // colors, only as far as it is there itself.
  Uint32List _holding(BitmapLayer base, List<BitmapLayer> clipped) {
    final out = Uint32List.fromList([
      for (final pixel in base.pixels) pixel | 0xFF000000,
    ]);
    for (final layer in clipped) {
      _lay(layer, out);
    }
    for (var i = 0; i < out.length; i++) {
      out[i] = (out[i] & 0x00FFFFFF) | (base.pixels[i] & 0xFF000000);
    }
    return out;
  }

  // How much of [layer] is there at each pixel, from 0 to 255.
  Uint8List _shown(BitmapLayer layer) {
    final out = Uint8List(width * height);
    if (!layer.visible) return out;
    final shows = _shows(layer.mask, layer.vector);
    for (var i = 0; i < out.length; i++) {
      out[i] =
          ((layer.pixels[i] >>> 24) * layer.opacity * (shows?[i] ?? 255) / 255)
              .round();
    }
    return out;
  }

  // What shows through both masks, from 0 to 255; null when neither hides.
  Uint8List? _shows(LayerMask? mask, VectorMask? vector) {
    final pixels = mask == null ? null : _maskShows(mask);
    final drawn = vector == null ? null : _vectorShows(vector);
    if (pixels == null || drawn == null) return pixels ?? drawn;
    return Uint8List.fromList([
      for (var i = 0; i < pixels.length; i++) pixels[i] * drawn[i] ~/ 255,
    ]);
  }

  // What masks show is worked out once, and kept until a mask's grays are
  // written to or its settings change.
  final Expando<(double, double, Uint8List)> _maskValues = Expando();
  final Expando<(int, int, Uint8List)> _vectorValues = Expando();

  Uint8List? _maskShows(LayerMask mask) {
    if (!mask.enabled) return null;
    final kept = _maskValues[mask.pixels];
    if (kept != null && kept.$1 == mask.density && kept.$2 == mask.feather) {
      return kept.$3;
    }
    final values = mask.shows(width, height)!;
    _maskValues[mask.pixels] = (mask.density, mask.feather, values);
    return values;
  }

  Uint8List? _vectorShows(VectorMask vector) {
    final kept = _vectorValues[vector];
    if (kept != null && kept.$1 == width && kept.$2 == height) return kept.$3;
    final values = vector.shows(width, height);
    if (values != null) _vectorValues[vector] = (width, height, values);
    return values;
  }

  static void _blacken(Uint32List out) {
    for (var i = 0; i < out.length; i++) {
      out[i] = _over(out[i], 1, 0xFF000000);
    }
  }

  void _lay(BitmapLayer layer, Uint32List out, [Uint8List? within]) {
    if (!layer.visible) return;
    final shows = _shows(layer.mask, layer.vector);
    void lay(Uint32List pixels, LayerBlend blend, [Uint8List? shows]) {
      for (var i = 0; i < out.length; i++) {
        var amount = layer.opacity;
        if (shows != null) amount *= shows[i] / 255;
        if (within != null) amount *= within[i] / 255;
        out[i] = _over(
          blend == LayerBlend.normal
              ? pixels[i]
              : _blended(blend, pixels[i], out[i]),
          amount,
          out[i],
        );
      }
    }

    final style = layer.style;
    if (style == null || style.shown.isEmpty) {
      lay(layer.pixels, layer.blend, shows);
      return;
    }
    final drawn = drawStyle(style, layer.pixels, shows, width, height);
    for (final pass in drawn.behind) {
      lay(pass.pixels, pass.blend);
    }
    lay(drawn.content, layer.blend);
    for (final pass in drawn.over) {
      lay(pass.pixels, pass.blend);
    }
  }

  // [top] with its colors mixed with [under]'s, as far as [under] is there.
  static int _blended(LayerBlend blend, int top, int under) {
    final there = (under >>> 24) / 255;
    int channel(int shift) {
      final mine = (top >> shift) & 0xFF;
      final mixed = blend.mix(mine, (under >> shift) & 0xFF);
      return (mine + (mixed - mine) * there).round();
    }

    return (top & 0xFF000000) |
        (channel(16) << 16) |
        (channel(8) << 8) |
        channel(0);
  }

  static int _over(int top, double opacity, int under) {
    final a = (top >>> 24) / 255 * opacity;
    if (a == 0) return under;
    if (a == 1) return top;
    final b = (under >>> 24) / 255 * (1 - a);
    final alpha = a + b;
    int mix(int shift) =>
        ((((top >> shift) & 0xFF) * a + ((under >> shift) & 0xFF) * b) / alpha)
            .round();
    return ((alpha * 255).round() << 24) |
        (mix(16) << 16) |
        (mix(8) << 8) |
        mix(0);
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Starts a step that [undo] takes back as one.
  void beginStep() {
    if (locked) return;
    _remember();
    _own();
  }

  void _remember() {
    _undo.add(_now);
    if (_undo.length > undoLimit) _undo.removeAt(0);
    _redo.clear();
  }

  // Gives the active layer pixels of its own to draw on.
  void _own() {
    _layers = [..._layers];
    final layer = _layers[_active];
    if (editingGroupMask case final id?) {
      final mask = groupById(id)!.mask!;
      _setGroup(
        id,
        (group) => group.copyWith(
          mask: mask.copyWith(pixels: Uint32List.fromList(mask.pixels)),
        ),
      );
      return;
    }
    final mask = layer.mask;
    final owned = layer.copyWith(
      pixels: Uint32List.fromList(layer.pixels),
      mask: mask?.copyWith(pixels: Uint32List.fromList(mask.pixels)),
      // Drawn on, art is plain pixels.
      dropArt: !editingMask,
    );
    picks.moved(layer.pixels, owned.pixels);
    _layers[_active] = owned;
  }

  /// Takes the pixels back to how the step under way began, to draw its
  /// shape again as the pointer moves.
  void revertStep() {
    if (locked || _undo.isEmpty) return;
    final step = _undo.last;
    _layers = step.layers;
    _active = step.active;
    _repick(step);
    _own();
    _revision++;
  }

  /// Colors the [kind] of shape in the box with the two pixels as corners,
  /// its outline or, [filled], all of it.
  void shape(
    ShapeKind kind,
    int x1,
    int y1,
    int x2,
    int y2,
    int color, {
    bool filled = false,
    int width = 1,
  }) {
    final box = PixelRect.between(x1, y1, x2, y2);
    final pixels = ShapeArt.box(
      kind,
      Rect.fromLTWH(
        box.left.toDouble(),
        box.top.toDouble(),
        box.width.toDouble(),
        box.height.toDouble(),
      ),
      stroke: 1,
      fill: filled ? 1 : 0,
      width: width,
    ).render(this.width, height);
    for (var i = 0; i < pixels.length; i++) {
      if (pixels[i] != 0) setPixel(i % this.width, i ~/ this.width, color);
    }
  }

  void undo() => _step(_undo, _redo);

  void redo() => _step(_redo, _undo);

  void _step(List<_Step> from, List<_Step> to) {
    if (from.isEmpty) return;
    to.add(_now);
    final step = from.removeLast();
    // Another layer is drawn on: its pixels, not a mask left picked.
    final moved =
        step.active != _active || step.layers.length != _layers.length;
    _layers = step.layers;
    _active = step.active;
    if (moved) _leaveMask();
    _width = step.width;
    _height = step.height;
    _origin = step.origin;
    _workPath = step.workPath;
    _repick(step);
    _revision++;
  }

  // The layers picked at [step], by the pixels they had then.
  void _repick(_Step step) {
    picks.picked
      ..clear()
      ..addAll(step.picked);
    picks.changed();
  }

  /// Makes the canvas [width] by [height], with what was at its first pixel now
  /// at [dx], [dy], as one step. What falls outside is cut off. What the bottom
  /// layer of a bitmap without transparency gains is [fill].
  void resizeCanvas(
    int width,
    int height, {
    required int dx,
    required int dy,
    required int fill,
  }) {
    if (width == _width && height == _height && dx == 0 && dy == 0) return;
    _remember();
    final (from, to) = ((_width, _height), (width, height));
    Uint32List move(Uint32List pixels, int blank) =>
        _shifted(pixels, from, to, (dx, dy), blank);
    final by = Offset(dx.toDouble(), dy.toDouble());
    LayerArt? moved(LayerArt? art) => _movedArt(art, from, to, (dx, dy));

    _layers = [
      for (final (i, layer) in _layers.indexed)
        layer.copyWith(
          pixels: move(layer.pixels, i == 0 && !isPng ? fill : 0),
          mask: layer.mask?.copyWith(
            pixels: move(layer.mask!.pixels, 0xFFFFFFFF),
          ),
          art: moved(layer.art),
          vector: layer.vector?.moved(by),
        ),
    ];
    _workPath = _workPath?.mapped((p) => p + by);
    final groups = <int, LayerGroup>{};
    for (final group in _layers.expand(groupsOf)) {
      groups[group.id] = group;
    }
    for (final MapEntry(key: id, value: group) in groups.entries) {
      final mask = group.mask;
      if (mask == null && group.vector == null) continue;
      _setGroup(
        id,
        (g) => g.copyWith(
          mask: mask?.copyWith(pixels: move(mask.pixels, 0xFFFFFFFF)),
          vector: group.vector?.moved(by),
        ),
      );
    }
    _width = width;
    _height = height;
    _origin = (_origin.$1 + dx, _origin.$2 + dy);
    _revision++;
  }

  // The art [by] further on in a canvas of another size.
  LayerArt? _movedArt(
    LayerArt? art,
    (int, int) from,
    (int, int) to,
    (int, int) by,
  ) {
    final offset = Offset(by.$1.toDouble(), by.$2.toDouble());
    // A gradient keeps to the pixels it covered.
    PixelSelection covered(PixelSelection? within) {
      final was = Uint32List(from.$1 * from.$2);
      for (var i = 0; i < was.length; i++) {
        was[i] = within == null ? 255 : within.mask[i];
      }
      return PixelSelection.masked(
        to.$1,
        to.$2,
        Uint8List.fromList(_shifted(was, from, to, by, 0)),
      );
    }

    return switch (art) {
      final GradientArt gradient => GradientArt(
        from: gradient.from + offset,
        to: gradient.to + offset,
        start: gradient.start,
        end: gradient.end,
        radial: gradient.radial,
        within: covered(gradient.within),
      ),
      final art? => art.moved(offset),
      null => null,
    };
  }

  /// Begins moving the group [id] as one; null where one of its layers is
  /// locked.
  GroupMove? startGroupMove(int id) {
    final members = _layers.where(
      (layer) => groupsOf(layer).any((g) => g.id == id),
    );
    if (members.isEmpty || members.any((layer) => layer.locked)) return null;
    return GroupMove._(
      this,
      id,
      membersOf(id).toSet(),
      List.of(_layers),
      _revision,
    );
  }

  /// Begins moving the layers at [indices] together; null where one of them is
  /// locked.
  GroupMove? startLayersMove(Iterable<int> indices) {
    final members = indices.toSet();
    if (members.isEmpty || members.any((i) => _layers[i].locked)) return null;
    return GroupMove._(this, null, members, List.of(_layers), _revision);
  }

  /// Puts the group of [move] [dx], [dy] from where it was when [move] began,
  /// with its linked masks. [fill] is what the bottom layer of a bitmap
  /// without transparency is left with.
  void moveGroup(GroupMove move, int dx, int dy, {required int fill}) {
    if (!move.stepped) {
      _remember();
      move.stepped = true;
    }
    move.by = (dx, dy);
    final size = (_width, _height);
    final offset = Offset(dx.toDouble(), dy.toDouble());
    LayerMask? mask(LayerMask? mask) => mask == null || !mask.linked
        ? mask
        : mask.copyWith(
            pixels: _shifted(
              mask.pixels,
              size,
              size,
              (dx, dy),
              mask.pixels.first,
            ),
          );
    VectorMask? vector(VectorMask? vector) =>
        vector == null || !vector.linked ? vector : vector.moved(offset);

    // The group and those inside it, each once.
    final groups = <int, LayerGroup>{};
    for (final layer in move._before) {
      if (move.id == null) break;
      final path = groupsOf(layer);
      final at = path.indexWhere((g) => g.id == move.id);
      if (at < 0) continue;
      for (final group in path.skip(at)) {
        groups.putIfAbsent(
          group.id,
          () => group.copyWith(
            mask: mask(group.mask),
            vector: vector(group.vector),
          ),
        );
      }
    }
    _layers = [..._layers];
    for (final (i, layer) in move._before.indexed) {
      final path = groupsOf(layer);
      if (!move._members.contains(i)) continue;
      final pixels = _shifted(
        layer.pixels,
        size,
        size,
        (dx, dy),
        i == 0 && !isPng ? fill : 0,
      );
      picks.moved(_layers[i].pixels, pixels);
      _layers[i] = _inGroups(
        layer.copyWith(
          pixels: pixels,
          mask: mask(layer.mask),
          vector: vector(layer.vector),
          art: _movedArt(layer.art, size, size, (dx, dy)),
        ),
        [for (final group in path) groups[group.id] ?? group],
      );
    }
    move.revision = ++_revision;
  }

  // Changes the layers as one step.
  void _restack(void Function(List<BitmapLayer> layers) change) {
    _remember();
    _layers = [..._layers];
    change(_layers);
    _revision++;
  }

  /// What drawing is held to: brush, line and fill change a pixel only as far
  /// as this covers it. Null to draw anywhere.
  PixelSelection? clip;

  /// What is [coverage] of the way, out of 255, from the pixel [from] to [to].
  static int weigh(int from, int to, int coverage) => coverage >= 255
      ? to
      : coverage <= 0
      ? from
      : _between(from, to, coverage / 255);

  /// Puts [erased] where [within] picks, as far as it does.
  void erase(PixelSelection within, int erased) {
    if (locked) return;
    final to = _stored(erased);
    for (var i = 0; i < _pixels.length; i++) {
      if (within.mask[i] != 0) {
        _pixels[i] = weigh(_pixels[i], to, within.mask[i]);
      }
    }
    _maskValues[_pixels] = null;
    _revision++;
  }

  /// What the active layer is drawn from; null when it is plain pixels.
  LayerArt? get art => _layers[_active].art;

  /// Puts a layer drawn from [art] above the active one, as one step.
  void addArt(LayerArt art) =>
      _insert(BitmapLayer(art.render(width, height), art: art));

  // What was added is what commands act on, not what was picked before.
  void _unpick() {
    picks.picked.clear();
    picks.group = null;
  }

  // Above the active layer, in its group.
  void _insert(BitmapLayer layer) => _restack((layers) {
    _unpick();
    final group = layers[_active].group;
    // Among the layers clipped to one, it is clipped too.
    final held =
        _active + 1 < layers.length &&
        layers[_active + 1].clipped &&
        canClip(_active + 1);
    layers.insert(
      ++_active,
      layer.copyWith(group: group, clipped: held || layer.clipped),
    );
    _leaveMask();
  });

  /// Starts a step that changes the active layer's art.
  void beginArtStep() {
    if (locked) return;
    _remember();
    _layers = [..._layers];
  }

  /// Draws the active layer from [art] instead, within the step under way.
  void setArt(LayerArt art) {
    if (locked) return;
    final layer = _layers[_active];
    _layers = [..._layers];
    _layers[_active] = layer.copyWith(
      pixels: art.render(width, height),
      art: art,
    );
    _revision++;
  }

  /// The topmost layer whose art covers the pixel; null when none does.
  int? artAt(int x, int y) {
    if (!contains(x, y)) return null;
    for (var i = _layers.length - 1; i >= 0; i--) {
      final layer = _layers[i];
      if (layer.visible &&
          groupsOf(layer).every((g) => g.visible) &&
          !layer.locked &&
          layer.art != null &&
          layer.pixels[y * width + x] >>> 24 != 0) {
        return i;
      }
    }
    return null;
  }

  /// Puts a clear layer above the active one, and draws on it from now on.
  void addLayer(String name) =>
      _insert(BitmapLayer(Uint32List(width * height), name: name));

  /// Puts a copy of the active layer, called [name], above it.
  void duplicateLayer(String name) {
    final layer = _layers[_active];
    final mask = layer.mask;
    _insert(
      layer.copyWith(
        // Its own, so that the two layers are told apart.
        pixels: Uint32List.fromList(layer.pixels),
        mask: mask?.copyWith(pixels: Uint32List.fromList(mask.pixels)),
        name: name,
        locked: false,
      ),
    );
  }

  /// Whether the active layer can be joined with the one under it: both are
  /// seen, neither is locked, and they are in the same group or in none.
  bool get canMergeDown {
    if (_active == 0) return false;
    final top = _layers[_active], under = _layers[_active - 1];
    return !top.locked &&
        !under.locked &&
        top.visible &&
        under.visible &&
        top.group?.id == under.group?.id;
  }

  /// Joins the active layer with the one under it, keeping that one's name.
  void mergeDown() {
    if (!canMergeDown) return;
    final out = Uint32List(width * height);
    final (below, above) = (_layers[_active - 1], _layers[_active]);
    if (above.clipped && !below.clipped) {
      _lay(below.copyWith(pixels: _holding(below, [above])), out);
    } else {
      // What is below shows only where its own base does.
      var base = _active - 1;
      while (base > 0 && _layers[base].clipped) {
        base--;
      }
      final within = below.clipped && !above.clipped
          ? _shown(_layers[base])
          : null;
      _lay(below, out, within);
      _lay(above, out);
    }
    // The bottom of a bitmap has no transparency.
    if (!isPng && _active == 1) _blacken(out);
    _restack((layers) {
      final under = layers[_active - 1];
      layers
        ..[_active - 1] = BitmapLayer(
          out,
          name: under.name,
          group: under.group,
          blend: under.blend,
          clipped: under.clipped && above.clipped,
        )
        ..removeAt(_active);
      _active--;
      _onMask = false;
    });
  }

  /// Joins all the layers into one that looks as they did.
  void flatten() {
    if (!canFlatten) return;
    final seen = Uint32List.fromList(_composite);
    _restack((layers) {
      layers
        ..clear()
        ..add(BitmapLayer(seen));
      _active = 0;
      _onMask = false;
    });
  }

  /// Moves the layer at [from] to be at [to], and draws on it. With [into] it
  /// also goes into that group, which it may not have to move to do.
  void moveLayerTo(int from, int to, {int? into}) {
    final joins =
        into != null &&
        from >= 0 &&
        from < _layers.length &&
        !groupsOf(_layers[from]).any((g) => g.id == into);
    if ((from == to && !joins) ||
        from < 0 ||
        from >= _layers.length ||
        to < 0 ||
        to >= _layers.length ||
        _layers[from].locked) {
      return;
    }
    final before = _layers;
    _restack((layers) {
      final moving = layers[from].pixels;
      layers.insert(to, layers.removeAt(from));
      _active = to;
      _onMask = false;
      _regroup(layers, to);
      if (into != null && !groupsOf(layers[to]).any((g) => g.id == into)) {
        // The group and those around it, as a member of it has them.
        final member = layers
            .map(groupsOf)
            .firstWhere(
              (groups) => groups.any((g) => g.id == into),
              orElse: () => const [],
            );
        if (member.isNotEmpty) {
          layers[to] = _inGroups(
            layers[to],
            member.sublist(0, member.indexWhere((g) => g.id == into) + 1),
          );
        }
      }
      _reclip(before, layers, Set.identity()..add(moving));
    });
  }

  // A moved layer joins the groups both its new neighbors are in, stays in
  // those of its own that either of them is in, and keeps a group it is alone
  // in unless it lands in another.
  void _regroup(List<BitmapLayer> layers, int at) {
    final layer = layers[at];
    final own = groupsOf(layer);
    final below = at > 0 ? groupsOf(layers[at - 1]) : const <LayerGroup>[];
    final above = at < layers.length - 1
        ? groupsOf(layers[at + 1])
        : const <LayerGroup>[];
    var groups = below.sublist(0, sharedGroups(below, above));
    for (final side in [below, above]) {
      final kept = sharedGroups(own, side);
      if (kept > groups.length) groups = side.sublist(0, kept);
    }
    var alone = own.length;
    while (alone > 0 &&
        !layers.any(
          (other) =>
              !identical(other, layer) &&
              groupsOf(other).any((g) => g.id == own[alone - 1].id),
        )) {
      alone--;
    }
    // Every group of its own that would end with its leaving.
    if (alone < own.length && sharedGroups(own, groups) == groups.length) {
      groups = own;
    }
    layers[at] = _inGroups(layer, groups);
  }

  static BitmapLayer _inGroups(BitmapLayer layer, List<LayerGroup> groups) {
    final group = LayerGroup.nest(groups);
    return group == null
        ? layer.copyWith(ungrouped: true)
        : layer.copyWith(group: group);
  }

  /// The layers in the group [id], from the bottom.
  List<int> membersOf(int id) => [
    for (final (i, layer) in _layers.indexed)
      if (groupsOf(layer).any((g) => g.id == id)) i,
  ];

  /// Moves the layers at [indices] to where the layer at [at] is now, into the
  /// groups [into]. With [whole], they are the group of that id, which stays
  /// one. A locked layer stays where it is, and so do those moved with it.
  void placeLayers(
    Iterable<int> indices, {
    required int at,
    required List<LayerGroup> into,
    int? whole,
  }) {
    final picked = indices.toSet().toList()..sort();
    if (picked.isEmpty ||
        picked.any((i) => _layers[i].locked) ||
        into.any((group) => group.id == whole)) {
      return;
    }
    final block = [
      for (final i in picked)
        _inGroups(_layers[i], [
          ...into,
          if (whole != null)
            ...groupsOf(_layers[i]).skipWhile((g) => g.id != whole),
        ]),
    ];
    final next = [
      for (final (i, layer) in _layers.indexed)
        if (!picked.contains(i)) layer,
    ]..insertAll(at - picked.where((i) => i < at).length, block);
    String nesting(BitmapLayer layer) =>
        groupsOf(layer).map((g) => g.id).join(",");
    final same = next.indexed.every(
      (entry) =>
          identical(entry.$2.pixels, _layers[entry.$1].pixels) &&
          nesting(entry.$2) == nesting(_layers[entry.$1]),
    );
    if (same) return;
    final active = _layers[_active].pixels;
    final before = _layers;
    _restack((layers) {
      layers
        ..clear()
        ..addAll(next);
      _active = layers.indexWhere((l) => identical(l.pixels, active));
      _onMask = false;
      _reclip(before, layers, Set.identity()..addAll(block.map(_pixelsOf)));
    });
  }

  /// Deletes the layers at [indices] as one step, where one is left and none
  /// is locked.
  void removeLayers(Iterable<int> indices) {
    final gone = indices.toSet();
    if (gone.isEmpty ||
        gone.length >= _layers.length ||
        gone.any((i) => _layers[i].locked)) {
      return;
    }
    final at = gone.reduce(min);
    final before = _layers;
    _restack((layers) {
      final kept = [
        for (final (i, layer) in layers.indexed)
          if (!gone.contains(i)) layer,
      ];
      layers
        ..clear()
        ..addAll(kept);
      _active = max(0, min(at, layers.length) - 1);
      _reclip(before, layers, Set.identity());
    });
    _leaveMask();
  }

  static Uint32List _pixelsOf(BitmapLayer layer) => layer.pixels;

  // Keeps clipping right after [before] became [after] with the layers of
  // [moved] put where they are. One whose base is gone is let go rather than
  // clipped to another, and one put in among clipped layers joins them. A
  // base never becomes clipped, and neither does the bottom layer.
  void _reclip(
    List<BitmapLayer> before,
    List<BitmapLayer> after,
    Set<Uint32List> moved,
  ) {
    final bases = Map<Uint32List, Uint32List>.identity();
    Uint32List? base;
    for (final layer in before) {
      if (layer.clipped && base != null) {
        bases[layer.pixels] = base;
      } else {
        base = layer.pixels;
      }
    }
    final wereBases = Set<Uint32List>.identity()..addAll(bases.values);
    // Whether a moved layer may become one of those clipped around it.
    bool joins(Uint32List pixels) =>
        moved.contains(pixels) && !wereBases.contains(pixels);
    bool found(int i) {
      final had = bases[after[i].pixels];
      // A layer new to the picture stays clipped to what it came with, or
      // among the clipped layers it is put in.
      if (had == null) {
        return i > 0 &&
            (after[i - 1].clipped || moved.contains(after[i - 1].pixels));
      }
      for (var j = i - 1; j >= 0; j--) {
        if (identical(after[j].pixels, had)) return true;
        if (!after[j].clipped && !joins(after[j].pixels)) break;
      }
      return false;
    }

    for (var i = 0; i < after.length; i++) {
      if (after[i].clipped && !found(i)) {
        after[i] = after[i].copyWith(clipped: false);
      }
    }
    for (var i = after.length - 1; i > 0; i--) {
      if (after[i].clipped || !joins(after[i].pixels)) continue;
      var above = i + 1;
      while (above < after.length && joins(after[above].pixels)) {
        above++;
      }
      if (above < after.length && after[above].clipped) {
        after[i] = after[i].copyWith(clipped: true);
      }
    }
    for (var i = 0; i < after.length; i++) {
      if (after[i].clipped && !canClip(i)) {
        after[i] = after[i].copyWith(clipped: false);
      }
    }
  }

  // A layer with pixels of its own, so that the copy is told apart.
  static BitmapLayer _copyOf(BitmapLayer layer, {String? name}) {
    final mask = layer.mask;
    return layer.copyWith(
      pixels: Uint32List.fromList(layer.pixels),
      mask: mask?.copyWith(pixels: Uint32List.fromList(mask.pixels)),
      name: name,
      locked: false,
    );
  }

  /// Puts a copy of each layer at [indices] above it, called what [name] says.
  void duplicateLayers(
    Iterable<int> indices,
    String Function(BitmapLayer) name,
  ) {
    final picked = indices.toSet().toList()..sort();
    if (picked.isEmpty) return;
    final copies = [
      for (final i in picked) _copyOf(_layers[i], name: name(_layers[i])),
    ];
    // A copy goes right above its layer, but one of a base, and those of the
    // layers clipped to it, go above all that is clipped to the original.
    final after = <int, List<BitmapLayer>>{};
    var base = 0;
    var top = 0;
    for (var i = 0; i < _layers.length; i++) {
      if (!_layers[i].clipped) base = i;
      final at = picked.indexOf(i);
      if (at < 0) continue;
      top = i;
      if (picked.contains(base)) {
        top = base;
        while (top + 1 < _layers.length && _layers[top + 1].clipped) {
          top++;
        }
      }
      (after[top] ??= []).add(copies[at]);
    }
    _restack((layers) {
      for (final at in after.keys.toList()..sort((a, b) => b - a)) {
        layers.insertAll(at + 1, after[at]!);
      }
      _active = layers.indexWhere(
        (layer) => identical(layer.pixels, copies.last.pixels),
      );
      _onMask = false;
    });
    if (copies.length > 1) {
      picks.picked
        ..clear()
        ..addAll(copies.map(_pixelsOf));
    } else {
      picks.picked.clear();
    }
  }

  /// Puts a copy of the group [id], called [name], above it.
  void duplicateGroup(int id, String name) {
    final members = membersOf(id);
    if (members.isEmpty) return;
    var free = _nextGroup;
    final ids = <int, int>{};
    BitmapLayer renumbered(BitmapLayer layer) {
      final groups = groupsOf(layer);
      final from = groups.indexWhere((g) => g.id == id);
      return _inGroups(_copyOf(layer), [
        ...groups.take(from),
        for (final g in groups.skip(from))
          LayerGroup(
            ids.putIfAbsent(g.id, () => free++),
            name: g.id == id ? name : g.name,
            visible: g.visible,
            opacity: g.opacity,
            mask: g.mask,
            vector: g.vector,
          ),
      ]);
    }

    final copies = [for (final i in members) renumbered(_layers[i])];
    _restack((layers) {
      _unpick();
      layers.insertAll(members.last + 1, copies);
      _active = members.last + copies.length;
      _onMask = false;
    });
  }

  /// Puts the group [id], with what is in it, in a new group called [name].
  void wrapGroup(int id, String name) {
    final members = membersOf(id);
    if (members.isEmpty) return;
    final made = LayerGroup(_nextGroup, name: name);
    _restack((layers) {
      for (final i in members) {
        final groups = groupsOf(layers[i]);
        final from = groups.indexWhere((g) => g.id == id);
        layers[i] = _inGroups(layers[i], [
          ...groups.take(from),
          made,
          ...groups.skip(from),
        ]);
      }
    });
  }

  /// The layers at [indices], to be pasted; with [whole], they are the group
  /// of that id. [name] is what each is called.
  CopiedLayers copyLayers(
    Iterable<int> indices,
    String Function(BitmapLayer) name, {
    int? whole,
  }) {
    final picked = indices.toSet().toList()..sort();
    return CopiedLayers(
      [
        for (final i in picked)
          _inGroups(
            _copyOf(_layers[i], name: name(_layers[i])),
            whole == null
                ? const []
                : groupsOf(
                    _layers[i],
                  ).skipWhile((g) => g.id != whole).toList(),
          ),
      ],
      width,
      height,
    );
  }

  /// Puts what was [copied] above the active layer, in the groups it is in,
  /// from the top left corner of this picture.
  void insertLayers(CopiedLayers copied) {
    if (copied.layers.isEmpty) return;
    final from = (copied.width, copied.height);
    final resized = from != (width, height);
    Uint32List fit(Uint32List pixels, int blank) =>
        _shifted(pixels, from, (width, height), (0, 0), blank);
    LayerMask? fitted(LayerMask? mask) => mask?.copyWith(
      pixels: resized
          ? fit(mask.pixels, 0xFFFFFFFF)
          : Uint32List.fromList(mask.pixels),
    );
    var free = _nextGroup;
    final ids = <int, int>{};
    final outer = groupsOf(_layers[_active]);
    final made = [
      for (final layer in copied.layers)
        _inGroups(
          layer.copyWith(
            pixels: resized
                ? fit(layer.pixels, 0)
                : Uint32List.fromList(layer.pixels),
            mask: fitted(layer.mask),
            // A shape or gradient is drawn for one size of picture.
            dropArt: resized,
          ),
          [
            ...outer,
            for (final g in groupsOf(layer))
              LayerGroup(
                ids.putIfAbsent(g.id, () => free++),
                name: g.name,
                visible: g.visible,
                opacity: g.opacity,
                mask: fitted(g.mask),
                vector: g.vector,
              ),
          ],
        ),
    ];
    final before = _layers;
    _restack((layers) {
      _unpick();
      layers.insertAll(_active + 1, made);
      _active += made.length;
      _onMask = false;
      _reclip(before, layers, Set.identity()..addAll(made.map(_pixelsOf)));
    });
  }

  /// Takes the active layer out; the last one stays.
  void removeLayer() {
    if (_layers.length < 2 || locked) return;
    final before = _layers;
    _restack((layers) {
      layers.removeAt(_active);
      if (_active == layers.length) _active--;
      _reclip(before, layers, Set.identity());
    });
    _leaveMask();
  }

  /// Deletes the group [id] with what is in it, where something else is left
  /// and nothing in it is locked.
  void removeGroup(int id) {
    bool inside(BitmapLayer layer) => groupsOf(layer).any((g) => g.id == id);
    final members = _layers.where(inside);
    if (members.isEmpty ||
        members.length == _layers.length ||
        members.any((layer) => layer.locked)) {
      return;
    }
    final at = _layers.indexWhere(inside);
    final before = _layers;
    _restack((layers) {
      layers.removeWhere(inside);
      _active = max(0, min(at, layers.length) - 1);
      _reclip(before, layers, Set.identity());
    });
    _leaveMask();
  }

  /// Moves the active layer up (1) or down (-1).
  void moveLayer(int by) => moveLayerTo(_active, _active + by);

  /// Changes each of the layers at [indices] as [change] says, as one step.
  void changeLayers(
    Iterable<int> indices,
    BitmapLayer Function(BitmapLayer) change,
  ) {
    final picked = indices.toList();
    _restack((layers) {
      for (final i in picked) {
        final pixels = layers[i].pixels;
        layers[i] = change(layers[i]);
        picks.moved(pixels, layers[i].pixels);
      }
    });
  }

  void showLayer(int index, {required bool visible}) => _restack(
    (layers) => layers[index] = layers[index].copyWith(visible: visible),
  );

  /// Gives the active layer the effects in [style], or with null none.
  void setStyle(LayerStyle? style) {
    if (locked || _layers[_active].style == style) return;
    _restack(
      (layers) => layers[_active] = layers[_active].copyWith(
        style: style,
        dropStyle: style == null,
      ),
    );
  }

  /// Shows [style] on the layer at [index] without a step to undo, while it is
  /// being chosen; the one it had is put back before it is set.
  void previewStyle(int index, LayerStyle? style) {
    _layers = [..._layers]
      ..[index] = _layers[index].copyWith(
        style: style,
        dropStyle: style == null,
      );
    _revision++;
  }

  void setBlend(LayerBlend blend) {
    if (locked || blend == _layers[_active].blend) return;
    _restack(
      (layers) => layers[_active] = layers[_active].copyWith(blend: blend),
    );
  }

  /// Puts a layer of [pixels], called [name], above the active one.
  void addPixels(Uint32List pixels, String name) =>
      _insert(BitmapLayer(pixels, name: name));

  void setOpacity(double opacity) {
    if (locked) return;
    _restack(
      (layers) => layers[_active] = layers[_active].copyWith(
        opacity: opacity.clamp(0, 1),
      ),
    );
  }

  void lockLayer(int index, {required bool locked}) => _restack(
    (layers) => layers[index] = layers[index].copyWith(locked: locked),
  );

  void renameLayer(int index, String name) {
    if (_layers[index].locked || _layers[index].name == name) return;
    _restack((layers) => layers[index] = layers[index].copyWith(name: name));
  }

  void renameGroup(int id, String name) =>
      _changeGroup(id, (group) => group.copyWith(name: name));

  // An id no group has yet.
  int get _nextGroup =>
      _layers.expand(groupsOf).fold(0, (most, group) => max(most, group.id)) +
      1;

  /// Puts the layers at [indices] next to each other, where the top one of
  /// them is, in a new group of [name] inside the groups they all share. A
  /// group of which every layer is picked goes in whole.
  void groupLayers(Iterable<int> indices, String name) {
    final picked = {
      for (final i in indices)
        if (i >= 0 && i < _layers.length) i,
    }.toList()..sort();
    if (picked.length < 2) return;
    final group = LayerGroup(_nextGroup, name: name);
    var shared = groupsOf(_layers[picked.first]);
    for (final i in picked) {
      shared = shared.sublist(
        0,
        sharedGroups(shared, groupsOf(_layers[i])),
      );
    }
    bool whole(int id) => [
      for (final (i, layer) in _layers.indexed)
        if (groupsOf(layer).any((g) => g.id == id)) i,
    ].every(picked.contains);
    final block = [
      for (final i in picked)
        _inGroups(_layers[i], [
          ...shared,
          group,
          ...groupsOf(_layers[i])
              .skip(shared.length)
              .skipWhile(
                (g) => !whole(g.id),
              ),
        ]),
    ];
    final active = _layers[_active].pixels;
    final rest = [
      for (final (i, layer) in _layers.indexed)
        if (!picked.contains(i)) layer,
    ];
    var at = picked.last + 1 - picked.length;
    // Not in the middle of a group further in.
    while (at > 0 &&
        at < rest.length &&
        sharedGroups(groupsOf(rest[at - 1]), groupsOf(rest[at])) >
            shared.length) {
      at++;
    }
    _restack((layers) {
      layers
        ..clear()
        ..addAll(rest)
        ..insertAll(at, block);
      _active = layers.indexWhere((l) => identical(l.pixels, active));
      _onMask = false;
    });
  }

  /// Takes the group [id] away, leaving its layers and groups where they are.
  void dissolveGroup(int id) {
    if (!_layers.any((l) => groupsOf(l).any((g) => g.id == id))) return;
    _restack((layers) {
      for (final (i, layer) in layers.indexed) {
        final groups = groupsOf(layer);
        if (!groups.any((g) => g.id == id)) continue;
        layers[i] = _inGroups(layer, [
          for (final group in groups)
            if (group.id != id) group,
        ]);
      }
    });
  }

  /// Puts the active layer in a new group of [name] to itself; one already in
  /// a group gets it inside that.
  void group(String name) {
    final made = LayerGroup(_nextGroup, name: name);
    _restack((layers) {
      layers[_active] = _inGroups(layers[_active], [
        ...groupsOf(layers[_active]),
        made,
      ]);
    });
  }

  /// Takes the active layer out of its innermost group, to just above it.
  void ungroup() {
    final own = groupsOf(_layers[_active]);
    if (own.isEmpty) return;
    _restack((layers) {
      final layer = _inGroups(
        layers.removeAt(_active),
        own.sublist(0, own.length - 1),
      );
      var to = _active;
      while (to < layers.length &&
          groupsOf(layers[to]).any((g) => g.id == own.last.id)) {
        to++;
      }
      layers.insert(to, layer);
      _active = to;
    });
  }

  void showGroup(int id, {required bool visible}) =>
      _changeGroup(id, (group) => group.copyWith(visible: visible));

  void setGroupOpacity(int id, double opacity) => _changeGroup(
    id,
    (group) => group.copyWith(opacity: opacity.clamp(0, 1)),
  );

  void _changeGroup(int id, LayerGroup Function(LayerGroup) change) {
    if (groupById(id) == null) return;
    _remember();
    _layers = [..._layers];
    _setGroup(id, change);
    _revision++;
  }

  // Puts what [change] makes of the group [id] in the place of it everywhere.
  void _setGroup(int id, LayerGroup Function(LayerGroup) change) {
    final made = change(groupById(id)!);
    for (final (i, layer) in _layers.indexed) {
      final groups = groupsOf(layer);
      if (!groups.any((g) => g.id == id)) continue;
      _layers[i] = _inGroups(layer, [
        for (final group in groups) group.id == id ? made : group,
      ]);
    }
  }

  /// The mask of the group [group], or of the active layer.
  LayerMask? maskOf([int? group]) =>
      group == null ? _layers[_active].mask : groupById(group)?.mask;

  // Sets or takes away the mask of a group or of the active layer, as a step.
  void _putMask(int? group, LayerMask? mask) {
    if (group != null) {
      _changeGroup(
        group,
        (g) => g.copyWith(mask: mask, dropMask: mask == null),
      );
    } else {
      _restack(
        (layers) => layers[_active] = layers[_active].copyWith(
          mask: mask,
          dropMask: mask == null,
        ),
      );
    }
  }

  /// Gives a group, or the active layer, a mask and draws on it from now on. It
  /// shows everything, or with [from] what that picks; with [hide], the
  /// opposite.
  void addMask({PixelSelection? from, bool hide = false, int? group}) {
    if (locked || maskOf(group) != null) return;
    final mask = Uint32List.fromList([
      for (var i = 0; i < width * height; i++)
        () {
          final picked = from?.mask[i] ?? 255;
          final gray = hide ? 255 - picked : picked;
          return 0xFF000000 | gray << 16 | gray << 8 | gray;
        }(),
    ]);
    _putMask(group, LayerMask(mask));
    _onMask = true;
    _maskGroup = group;
  }

  /// Turns the active layer's transparency into its mask.
  void addMaskFromTransparency() {
    final layer = _layers[_active];
    if (layer.locked || layer.mask != null) return;
    final mask = Uint32List.fromList([
      for (final pixel in layer.pixels) 0xFF000000 | (pixel >>> 24) * 0x010101,
    ]);
    final pixels = Uint32List.fromList([
      for (final pixel in layer.pixels) pixel | 0xFF000000,
    ]);
    picks.moved(layer.pixels, pixels);
    _restack(
      (layers) => layers[_active] = layer.copyWith(
        pixels: pixels,
        mask: LayerMask(mask),
        dropArt: true,
      ),
    );
    _onMask = true;
    _maskGroup = null;
  }

  void removeMask({int? group}) {
    if (locked || maskOf(group) == null) return;
    _putMask(group, null);
    _onMask = false;
  }

  /// Changes how a mask is used, its grays staying.
  void setMask({
    bool? enabled,
    bool? linked,
    double? density,
    double? feather,
    int? group,
  }) {
    final mask = maskOf(group);
    if (locked || mask == null) return;
    _putMask(
      group,
      mask.copyWith(
        enabled: enabled,
        linked: linked,
        density: density?.clamp(0, 1),
        feather: feather?.clamp(0, 250),
      ),
    );
  }

  /// Swaps what a mask hides and shows.
  void invertMask({int? group}) {
    final mask = maskOf(group);
    if (locked || mask == null) return;
    _putMask(
      group,
      mask.copyWith(
        pixels: Uint32List.fromList([
          for (final gray in mask.pixels) gray ^ 0x00FFFFFF,
        ]),
      ),
    );
  }

  /// What a mask shows, as a selection; null when it shows nothing, or there
  /// is none.
  PixelSelection? maskSelection({int? group, int? layer}) {
    final mask = layer == null ? maskOf(group) : _layers[layer].mask;
    if (mask == null) return null;
    final picked = PixelSelection.masked(
      width,
      height,
      mask.copyWith(enabled: true).shows(width, height)!,
    );
    return picked.bounds == null ? null : picked;
  }

  /// Moves a mask from the layer at [from], or the group [fromGroup], to the
  /// layer at [to] or the group [toGroup], replacing what that has, or with
  /// [copy] puts a copy there. With [vector] it is the vector mask.
  void moveMask(
    int from,
    int to, {
    bool copy = false,
    int? fromGroup,
    int? toGroup,
    bool vector = false,
  }) {
    if (fromGroup == toGroup && (fromGroup != null || from == to)) return;
    if (toGroup == null && _layers[to].locked) return;
    if (!copy && fromGroup == null && _layers[from].locked) return;
    final source = fromGroup == null ? null : groupById(fromGroup);
    final drawn = vector
        ? (fromGroup == null ? _layers[from].vector : source?.vector)
        : null;
    final grays = vector
        ? null
        : (fromGroup == null ? _layers[from].mask : source?.mask);
    if (drawn == null && grays == null) return;
    final mask = grays?.copyWith(pixels: Uint32List.fromList(grays.pixels));
    _remember();
    _layers = [..._layers];
    if (toGroup != null) {
      _setGroup(toGroup, (g) => g.copyWith(mask: mask, vector: drawn));
    } else {
      _layers[to] = _layers[to].copyWith(mask: mask, vector: drawn);
      _active = to;
    }
    if (!copy) {
      if (fromGroup != null) {
        _setGroup(
          fromGroup,
          (g) => g.copyWith(dropMask: !vector, dropVector: vector),
        );
      } else {
        _layers[from] = _layers[from].copyWith(
          dropMask: !vector,
          dropVector: vector,
        );
      }
    }
    _leaveMask();
    _revision++;
  }

  /// Gives a group, or the active layer, a vector mask with nothing drawn yet,
  /// showing everything or, with [hide], nothing; the pen then draws in it.
  void addEmptyVectorMask({bool hide = false, int? group}) {
    // One with nothing drawn in it yet is made the other way.
    final old = vectorOf(group);
    if (locked || (old != null && (!old.blank || old.hides == hide))) return;
    _stepVector(group, VectorMask(const VectorPath([]), hides: hide));
    editVector(group: group);
  }

  /// Turns a vector mask into grays on the layer mask; with one there already,
  /// what either hides stays hidden.
  void rasterizeVectorMask({int? group}) {
    final vector = vectorOf(group);
    if (locked || vector == null) return;
    final mask = maskOf(group);
    Uint32List grays(Uint8List values) => Uint32List.fromList([
      for (final gray in values) 0xFF000000 | gray * 0x010101,
    ]);
    final LayerMask made;
    if (mask == null) {
      // Its settings stay settings, to be changed still.
      final plain = vector.copyWith(enabled: true, density: 1, feather: 0);
      made = LayerMask(
        grays(
          plain.shows(width, height) ??
              (Uint8List(width * height)..fillRange(0, width * height, 255)),
        ),
        enabled: vector.enabled,
        linked: vector.linked,
        density: vector.density,
        feather: vector.feather,
      );
    } else {
      final shows = _shows(mask, vector);
      made = LayerMask(
        grays(
          shows ??
              (Uint8List(width * height)..fillRange(0, width * height, 255)),
        ),
        linked: mask.linked,
      );
    }
    _remember();
    _layers = [..._layers];
    if (group != null) {
      _setGroup(group, (g) => g.copyWith(mask: made, dropVector: true));
    } else {
      _layers[_active] = _layers[_active].copyWith(
        mask: made,
        dropVector: true,
      );
    }
    _leaveMask();
    _revision++;
  }

  /// Whether the layer at [index] has one under it, in its group, to clip to.
  bool canClip(int index) {
    if (index <= 0) return false;
    final (own, under) = (
      groupsOf(_layers[index]),
      groupsOf(_layers[index - 1]),
    );
    return own.length == under.length && sharedGroups(own, under) == own.length;
  }

  /// Clips the layer at [index] to the one under it, or lets it go.
  void setClipped(int index, {required bool clipped}) {
    if (_layers[index].clipped == clipped) return;
    if (clipped && !canClip(index)) return;
    _restack(
      (layers) => layers[index] = layers[index].copyWith(clipped: clipped),
    );
  }

  /// Makes what the mask hides transparent in the layer itself, and drops it.
  void applyMask() {
    final layer = _layers[_active];
    final mask = layer.mask;
    if (mask == null || layer.locked) return;
    final shows = mask.shows(width, height);
    final opaque = !isPng && _active == 0;
    final pixels = Uint32List.fromList([
      for (var i = 0; i < layer.pixels.length; i++)
        () {
          final pixel = layer.pixels[i];
          final alpha = (pixel >>> 24) * (shows?[i] ?? 255) ~/ 255;
          final masked = (pixel & 0x00FFFFFF) | (alpha << 24);
          return opaque ? _over(masked, 1, 0xFF000000) : masked;
        }(),
    ]);
    picks.moved(layer.pixels, pixels);
    _restack(
      (layers) => layers[_active] = layer.copyWith(
        pixels: pixels,
        dropMask: true,
        dropArt: true,
      ),
    );
    _onMask = false;
  }

  /// The path drawn that is no layer's mask; null for none.
  VectorPath? get workPath => _workPath;
  VectorPath? _workPath;

  set workPath(VectorPath? path) {
    _remember();
    _workPath = path == null || path.isEmpty ? null : path;
    _revision++;
  }

  bool _onVector = false;

  // The group whose vector mask the pen works, by id; null for the layer's.
  int? _vectorGroup;

  /// The vector mask of the group [group], or of the active layer.
  VectorMask? vectorOf([int? group]) =>
      group == null ? _layers[_active].vector : groupById(group)?.vector;

  /// Whether the pen works on a vector mask rather than the work path.
  bool get editingVector => _onVector && vectorOf(_vectorGroup) != null;

  /// The group whose vector mask the pen works; null when it is not a group's.
  int? get editingGroupVector => editingVector ? _vectorGroup : null;

  /// Works on the vector mask of the group [group], or of the active layer.
  void editVector({int? group}) {
    _onVector = true;
    _vectorGroup = group;
    _onMask = false;
    _viewFollows();
    _revision++;
  }

  /// Goes back from a vector mask to the work path.
  void leaveVector() {
    if (!_onVector) return;
    _onVector = false;
    _revision++;
  }

  /// The path the pen draws: the vector mask being worked on, else the work
  /// path.
  VectorPath? get penPath =>
      editingVector ? vectorOf(_vectorGroup)!.path : _workPath;

  /// Whether the pen's path is a locked layer's vector mask.
  bool get penLocked => editingVector && editingGroupVector == null && locked;

  /// Starts a step that changes the pen's path.
  void beginPathStep() {
    if (penLocked) return;
    _remember();
    _layers = [..._layers];
  }

  /// Changes the pen's path within the step under way.
  void setPenPath(VectorPath path) {
    if (penLocked) return;
    if (editingVector) {
      _putVector(
        _vectorGroup,
        vectorOf(_vectorGroup)!.copyWith(path: path),
      );
    } else {
      _workPath = path.isEmpty ? null : path;
    }
    _revision++;
  }

  /// Puts [path] in place of the active layer's vector mask's, within the step
  /// under way.
  void setVectorPath(VectorPath path) {
    final vector = _layers[_active].vector;
    if (vector == null) return;
    _layers = [..._layers];
    _putVector(null, vector.copyWith(path: path));
    _revision++;
  }

  /// Takes the active layer's linked masks where its art went, within the step
  /// under way: [to] gives where a point of the picture is now, [from] where
  /// one came from. [mask] and [vector] are as they were before the step.
  void carryMasks(
    LayerMask? mask,
    VectorMask? vector, {
    required Offset Function(Offset) to,
    required Offset Function(Offset) from,
  }) {
    var layer = _layers[_active];
    if (mask != null && mask.linked) {
      // What comes from beyond the picture is as the mask's corner is, so
      // that one hiding all around its shape goes on doing so.
      final pixels = Uint32List(width * height)
        ..fillRange(0, width * height, mask.pixels.first);
      for (var i = 0; i < pixels.length; i++) {
        final at = from(Offset(i % width + 0.5, i ~/ width + 0.5));
        final (x, y) = (at.dx.floor(), at.dy.floor());
        if (contains(x, y)) pixels[i] = mask.pixels[y * width + x];
      }
      layer = layer.copyWith(mask: mask.copyWith(pixels: pixels));
    }
    if (vector != null && vector.linked) {
      layer = layer.copyWith(
        vector: vector.copyWith(path: vector.path.mapped(to)),
      );
    }
    _layers = [..._layers];
    _layers[_active] = layer;
    _revision++;
  }

  // Sets or takes away a vector mask, within a step.
  void _putVector(int? group, VectorMask? vector) {
    if (group != null) {
      _setGroup(
        group,
        (g) => g.copyWith(vector: vector, dropVector: vector == null),
      );
    } else {
      _layers[_active] = _layers[_active].copyWith(
        vector: vector,
        dropVector: vector == null,
      );
    }
  }

  void _stepVector(int? group, VectorMask? vector) {
    if (group != null && groupById(group) == null) return;
    _remember();
    _layers = [..._layers];
    _putVector(group, vector);
    _revision++;
  }

  /// Makes the work path the vector mask of a group or of the active layer.
  void addVectorMask({int? group}) {
    final path = _workPath;
    if (locked || path == null || vectorOf(group) != null) return;
    _stepVector(group, VectorMask(path));
    editVector(group: group);
  }

  void removeVectorMask({int? group}) {
    if (locked || vectorOf(group) == null) return;
    _stepVector(group, null);
    _onVector = false;
  }

  /// Changes how a vector mask is used, its path staying.
  void setVectorMask({
    bool? enabled,
    bool? linked,
    double? density,
    double? feather,
    int? group,
  }) {
    final vector = vectorOf(group);
    if (locked || vector == null) return;
    _stepVector(
      group,
      vector.copyWith(
        enabled: enabled,
        linked: linked,
        density: density?.clamp(0, 1),
        feather: feather?.clamp(0, 250),
      ),
    );
  }

  /// What the pen's path encloses, its edge softened over [feather] pixels;
  /// null when it encloses nothing.
  PixelSelection? pathSelection({double feather = 0}) {
    final path = penPath;
    if (path == null) return null;
    var covered = path.coverage(width, height);
    if (feather > 0) covered = featherValues(covered, width, height, feather);
    final picked = PixelSelection.masked(width, height, covered);
    return picked.bounds == null ? null : picked;
  }

  /// Colors what the pen's path encloses, as one step.
  void fillPath(int color) =>
      _colorPath(penPath?.coverage(width, height), color);

  /// Colors a line [thickness] pixels wide along the pen's path, as one step.
  void strokePath(int color, double thickness) =>
      _colorPath(penPath?.strokeCoverage(width, height, thickness), color);

  void _colorPath(Uint8List? covered, int color) {
    if (locked || covered == null) return;
    beginStep();
    for (var i = 0; i < covered.length; i++) {
      if (covered[i] == 0) continue;
      final (x, y) = (i % width, i ~/ width);
      setPixel(x, y, weigh(layerPixel(x, y), _stored(color), covered[i]));
    }
    _revision++;
  }

  /// The layers as a project file keeps them.
  List<SkinLayer> saveLayers() => [
    for (final (i, layer) in _layers.indexed)
      SkinLayer(
        vector: _savedVector(layer.vector),
        workPath: i == 0 ? _workPath?.toJson() : null,
        name: layer.name,
        locked: layer.locked,
        visible: layer.visible,
        opacity: layer.opacity,
        png: _png(layer.pixels),
        mask: _savedMask(layer.mask),
        clipped: layer.clipped,
        group: _savedGroup(layer.group),
        art: layer.art?.toJson(),
        blend: layer.blend == LayerBlend.normal ? null : layer.blend.name,
        style: layer.style?.toJson(),
        windowArt: layer.windowArt,
      ),
  ];

  SkinMask? _savedMask(LayerMask? mask) => mask == null
      ? null
      : SkinMask(
          _png(mask.pixels),
          enabled: mask.enabled,
          linked: mask.linked,
          density: mask.density,
          feather: mask.feather,
        );

  SkinVectorMask? _savedVector(VectorMask? vector) => vector == null
      ? null
      : SkinVectorMask(
          vector.path.toJson(),
          enabled: vector.enabled,
          linked: vector.linked,
          density: vector.density,
          feather: vector.feather,
          hides: vector.hides,
        );

  SkinLayerGroup? _savedGroup(LayerGroup? group) => group == null
      ? null
      : SkinLayerGroup(
          id: group.id,
          name: group.name,
          visible: group.visible,
          opacity: group.opacity,
          parent: _savedGroup(group.parent),
          mask: _savedMask(group.mask),
          vector: _savedVector(group.vector),
        );

  Uint8List _png(Uint32List pixels) => img.encodePng(
    img.Image.fromBytes(
      width: width,
      height: height,
      bytes: _rgba(pixels).buffer,
      numChannels: 4,
    ),
  );

  /// Puts the layers of a project file in place of the flat picture, with
  /// nothing to undo. False, changing nothing, when one is not a picture of
  /// this size.
  bool loadLayers(List<SkinLayer> saved) {
    final loaded = <BitmapLayer>[];
    final groups = <int, LayerGroup>{};
    Uint32List? read(Uint8List png) {
      final one = BitmapDocument.decode("layer.png", png);
      return one == null || one.width != width || one.height != height
          ? null
          : one._layers.first.pixels;
    }

    var broken = false;
    LayerMask? loadMask(SkinMask? saved) {
      if (saved == null) return null;
      final pixels = read(saved.png);
      if (pixels == null) {
        broken = true;
        return null;
      }
      return LayerMask(
        pixels,
        enabled: saved.enabled,
        linked: saved.linked,
        density: saved.density,
        feather: saved.feather,
      );
    }

    VectorMask? loadVector(SkinVectorMask? saved) {
      if (saved == null) return null;
      final path = VectorPath.fromJson(saved.path);
      if (path == null) {
        broken = true;
        return null;
      }
      return VectorMask(
        path,
        enabled: saved.enabled,
        linked: saved.linked,
        density: saved.density,
        feather: saved.feather,
        hides: saved.hides,
      );
    }

    LayerGroup loadGroup(SkinLayerGroup group) => groups.putIfAbsent(
      group.id,
      () => LayerGroup(
        group.id,
        name: group.name,
        visible: group.visible,
        opacity: group.opacity,
        mask: loadMask(group.mask),
        vector: loadVector(group.vector),
        parent: switch (group.parent) {
          final parent? => loadGroup(parent),
          null => null,
        },
      ),
    );

    for (final layer in saved) {
      final pixels = read(layer.png);
      final mask = loadMask(layer.mask);
      final vector = loadVector(layer.vector);
      if (pixels == null || broken) return false;
      final group = layer.group;
      loaded.add(
        BitmapLayer(
          pixels,
          name: layer.name,
          locked: layer.locked,
          visible: layer.visible,
          opacity: layer.opacity,
          mask: mask,
          vector: vector,
          clipped: layer.clipped,
          group: group == null ? null : loadGroup(group),
          blend:
              LayerBlend.values.asNameMap()[layer.blend] ?? LayerBlend.normal,
          style: layer.style == null ? null : LayerStyle.fromJson(layer.style!),
          art: layer.art == null
              ? null
              : LayerArt.fromJson(layer.art!, width, height),
          windowArt: layer.windowArt,
        ),
      );
    }
    if (loaded.isEmpty || broken) return false;
    _layers = loaded;
    _active = loaded.length - 1;
    _workPath = switch (saved.first.workPath) {
      final json? => VectorPath.fromJson(json),
      null => null,
    };
    _revision++;
    return true;
  }

  // A mask takes grays, nothing painted as white; the bottom layer of a bitmap
  // without alpha takes every color as opaque.
  int _stored(int color) {
    if (editingMask) {
      if (color >>> 24 == 0) return 0xFFFFFFFF;
      final gray =
          (((color >> 16) & 0xFF) * 299 +
              ((color >> 8) & 0xFF) * 587 +
              (color & 0xFF) * 114) ~/
          1000;
      return 0xFF000000 | gray << 16 | gray << 8 | gray;
    }
    return isPng || _active > 0 ? color : color | 0xFF000000;
  }

  /// The color the active layer holds there.
  int layerPixel(int x, int y) => _pixels[y * width + x];

  /// Colors the pixel; outside the bitmap it does nothing.
  void setPixel(int x, int y, int color) {
    if (locked || !contains(x, y)) return;
    _write(y * width + x, _stored(color));
  }

  // Writes a pixel, weighed against what it was before the step where drawing
  // is held to a selection, so that going over it twice adds nothing.
  void _write(int i, int stored) {
    _maskValues[_pixels] = null;
    final coverage = clip?.mask[i] ?? 255;
    if (coverage == 0) return;
    if (clip == null) {
      _pixels[i] = stored;
    } else {
      _keepBase();
      _pixels[i] = weigh(_softBase[i], stored, coverage);
    }
    _revision++;
  }

  // The pixels a soft stroke draws on, as they were before it, and how much of
  // its color each has taken so far. A step owns its pixels, so another list
  // means another stroke.
  Uint32List? _softOn;
  late Uint32List _softBase;
  late Float64List _softTaken;

  /// Colors what a brush [size] pixels across covers at the pixel. Below full
  /// [hardness] the brush fades toward its edge, and dabs of one step do not
  /// build up where they overlap.
  void stamp(
    int x,
    int y,
    int color, {
    int size = 1,
    bool round = false,
    double hardness = 1,
    bool smooth = false,
  }) {
    final from = -(size ~/ 2);
    final middle = from + (size - 1) / 2;
    final radius = size / 2;
    final feather = radius * (1 - hardness);
    for (var dy = from; dy < from + size; dy++) {
      for (var dx = from; dx < from + size; dx++) {
        final (ox, oy) = (dx - middle, dy - middle);
        if (smooth) {
          // The brush: round, its edge graded by how much of a pixel it
          // takes.
          final edge = radius + 0.5 - sqrt(ox * ox + oy * oy);
          if (edge <= 0) continue;
          _soften(x + dx, y + dy, color, min(1, edge / (feather + 1)));
          continue;
        }
        if (round && ox * ox + oy * oy > radius * radius) continue;
        final distance = round
            ? sqrt(ox * ox + oy * oy)
            : max(ox.abs(), oy.abs());
        final coverage = feather <= 0
            ? 1.0
            : ((radius - distance) / feather).clamp(0.0, 1.0);
        if (hardness >= 1) {
          setPixel(x + dx, y + dy, color);
        } else {
          _soften(x + dx, y + dy, color, coverage);
        }
      }
    }
  }

  // Takes the pixel [coverage] of the way from what it was before the stroke to
  // the color.
  void _soften(int x, int y, int color, double coverage) {
    _maskValues[_pixels] = null;
    if (locked || !contains(x, y)) return;
    final i = y * width + x;
    final held = coverage * (clip?.mask[i] ?? 255) / 255;
    if (held == 0) return;
    _keepBase();
    if (held <= _softTaken[i]) return;
    _softTaken[i] = held;
    _pixels[i] = _between(_softBase[i], _stored(color), held);
    _revision++;
  }

  void _keepBase() {
    if (identical(_softOn, _pixels)) return;
    _softOn = _pixels;
    _softBase = Uint32List.fromList(_pixels);
    _softTaken = Float64List(_pixels.length);
  }

  // Alpha counts as weight, so a transparent end gives no color of its own.
  static int _between(int from, int to, double amount) {
    final a = (from >>> 24) * (1 - amount);
    final b = (to >>> 24) * amount;
    final alpha = a + b;
    if (alpha == 0) return from & 0x00FFFFFF;
    int mix(int shift) =>
        ((((from >> shift) & 0xFF) * a + ((to >> shift) & 0xFF) * b) / alpha)
            .round();
    return (alpha.round() << 24) | (mix(16) << 16) | (mix(8) << 8) | mix(0);
  }

  /// Colors a straight line from one pixel to the other, both included, with a
  /// brush [size] pixels across.
  void line(
    int x1,
    int y1,
    int x2,
    int y2,
    int color, {
    int size = 1,
    bool round = false,
    double hardness = 1,
    bool smooth = false,
  }) {
    final dx = (x2 - x1).abs();
    final dy = -(y2 - y1).abs();
    final sx = x1 < x2 ? 1 : -1;
    final sy = y1 < y2 ? 1 : -1;
    var error = dx + dy;
    var x = x1;
    var y = y1;
    while (true) {
      stamp(
        x,
        y,
        color,
        size: size,
        round: round,
        hardness: hardness,
        smooth: smooth,
      );
      if (x == x2 && y == y2) return;
      final twice = 2 * error;
      if (twice >= dy) {
        error += dy;
        x += sx;
      }
      if (twice <= dx) {
        error += dx;
        y += sy;
      }
    }
  }

  void fill(
    int x,
    int y,
    int color, {
    int tolerance = 0,
    bool contiguous = true,
  }) {
    if (locked) return;
    if (!contains(x, y)) return;
    final to = _stored(color);
    final picked = matching(
      x,
      y,
      tolerance: tolerance,
      contiguous: contiguous,
    );
    for (var i = 0; i < picked.length; i++) {
      if (picked[i] != 0 && _pixels[i] != to) _write(i, to);
    }
  }

  /// Marks, row by row, the pixels of the active layer no further than
  /// [tolerance] in any channel from the one at [x], [y]: those joined to it,
  /// or, not [contiguous], all of them.
  Uint8List matching(
    int x,
    int y, {
    int tolerance = 0,
    bool contiguous = true,
  }) {
    final marked = Uint8List(width * height);
    if (!contains(x, y)) return marked;
    final from = _pixels[y * width + x];
    bool like(int color) {
      for (var shift = 0; shift < 32; shift += 8) {
        if ((((color >> shift) & 0xFF) - ((from >> shift) & 0xFF)).abs() >
            tolerance) {
          return false;
        }
      }
      return true;
    }

    if (!contiguous) {
      for (var i = 0; i < marked.length; i++) {
        if (like(_pixels[i])) marked[i] = 1;
      }
      return marked;
    }
    final open = <int>[y * width + x];
    marked[open.first] = 1;
    while (open.isNotEmpty) {
      final at = open.removeLast();
      final px = at % width;
      for (final next in [
        if (px > 0) at - 1,
        if (px < width - 1) at + 1,
        if (at >= width) at - width,
        if (at + width < _pixels.length) at + width,
      ]) {
        if (marked[next] == 0 && like(_pixels[next])) {
          marked[next] = 1;
          open.add(next);
        }
      }
    }
    return marked;
  }

  /// The pixels of [rect] that are inside the bitmap; null when none are.
  /// With [coverage], each pixel is cut out only as far as it says, out of 255.
  PixelPatch? copy(PixelRect rect, {int Function(int x, int y)? coverage}) {
    final left = max(0, rect.left);
    final top = max(0, rect.top);
    final right = min(width, rect.left + rect.width);
    final bottom = min(height, rect.top + rect.height);
    if (right <= left || bottom <= top) return null;
    final w = right - left;
    final out = Uint32List(w * (bottom - top));
    for (var y = top; y < bottom; y++) {
      out.setRange(
        (y - top) * w,
        (y - top + 1) * w,
        _pixels,
        y * width + left,
      );
    }
    return PixelPatch(
      w,
      bottom - top,
      out,
      coverage == null
          ? null
          : Uint8List.fromList([
              for (var y = top; y < bottom; y++)
                for (var x = left; x < right; x++) coverage(x, y),
            ]),
    );
  }

  /// Lays [patch] with its top left corner at the pixel; what hangs over the
  /// edge is left out.
  void paste(PixelPatch patch, int x, int y) {
    for (var py = 0; py < patch.height; py++) {
      for (var px = 0; px < patch.width; px++) {
        final i = py * patch.width + px;
        final coverage = patch.mask?[i] ?? 255;
        if (coverage == 0 || !contains(x + px, y + py)) continue;
        setPixel(
          x + px,
          y + py,
          weigh(layerPixel(x + px, y + py), patch.pixels[i], coverage),
        );
      }
    }
  }

  /// Puts [patch] on a new layer called [name], its corner at the pixel, as
  /// one step.
  void pasteAsLayer(PixelPatch patch, int x, int y, String name) {
    final pixels = Uint32List(width * height);
    for (var py = max(0, -y); py < min(patch.height, height - y); py++) {
      for (var px = max(0, -x); px < min(patch.width, width - x); px++) {
        final i = py * patch.width + px;
        final color = patch.pixels[i];
        // What was only partly selected comes partly clear.
        final alpha = (color >>> 24) * (patch.mask?[i] ?? 255) ~/ 255;
        pixels[(y + py) * width + x + px] =
            (color & 0x00FFFFFF) | (alpha << 24);
      }
    }
    addPixels(pixels, name);
  }

  /// The picture in [bytes], made smaller where it does not fit [width] by
  /// [height]; null for bytes that are no picture. It is slow for a large one,
  /// so it takes what an isolate can be given.
  static PixelPatch? readPicture((Uint8List, int, int) asked) {
    final (bytes, width, height) = asked;
    img.Image? picture;
    try {
      picture = img.decodeImage(bytes);
    } on Object {
      return null;
    }
    if (picture == null) return null;
    final scale = min(
      1,
      min(width / picture.width, height / picture.height),
    ).toDouble();
    if (scale < 1) {
      picture = img.copyResize(
        picture,
        width: max(1, (picture.width * scale).round()),
        height: max(1, (picture.height * scale).round()),
        interpolation: img.Interpolation.average,
      );
    }
    final rgba = picture
        .convert(format: img.Format.uint8, numChannels: 4, alpha: 255)
        .getBytes(order: img.ChannelOrder.rgba);
    return PixelPatch(
      picture.width,
      picture.height,
      _argb(rgba, opaque: false),
    );
  }

  /// Puts [patch] on a new layer called [name], in the middle. Where it went.
  PixelRect placePatch(PixelPatch patch, String name) {
    final left = (width - patch.width) ~/ 2;
    final top = (height - patch.height) ~/ 2;
    pasteAsLayer(patch, left, top, name);
    return PixelRect(left, top, patch.width, patch.height);
  }

  /// Takes back the last step so that [redo] does not bring it again.
  void forgetStep() => _step(_undo, []);

  /// The colors used most, the most used first.
  List<int> palette([int limit = 24]) {
    final counts = <int, int>{};
    for (final c in _composite) {
      counts[c] = (counts[c] ?? 0) + 1;
    }
    final colors = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return colors.take(limit).toList();
  }
}
