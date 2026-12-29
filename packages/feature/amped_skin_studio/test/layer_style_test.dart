import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_style.dart";
import "package:flutter_test/flutter_test.dart";

const int _white = 0xFFFFFFFF;
const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _blue = 0xFF0000FF;

/// A white picture with a red square from 6 to 14 on a layer of its own.
BitmapDocument _doc() {
  final doc = BitmapDocument.filled(20, 20, _white, isPng: true)
    ..addLayer("a")
    ..beginStep();
  for (var y = 6; y < 14; y++) {
    for (var x = 6; x < 14; x++) {
      doc.setPixel(x, y, _red);
    }
  }
  return doc;
}

LayerStyle _with(LayerEffect effect) => LayerStyle({effect.kind: effect});

LayerEffect _effect(
  EffectKind kind, {
  int color = _blue,
  double size = 0,
  double distance = 0,
  double angle = 90,
}) => LayerEffect.of(kind).copyWith(
  color: color,
  color2: color,
  size: size,
  distance: distance,
  angle: angle,
  opacity: 1,
  blend: LayerBlend.normal,
);

void main() {
  test("a drop shadow falls away from the light, behind the layer", () {
    final doc = _doc()
      ..setStyle(
        _with(_effect(EffectKind.dropShadow, color: _black, distance: 3)),
      );
    // Lit from above, it falls three down.
    expect(doc.pixel(8, 15), _black);
    expect(doc.pixel(8, 5), _white);
    expect(doc.pixel(8, 8), _red, reason: "behind, not over");
    expect(doc.layers[1].pixels[15 * 20 + 8], 0, reason: "not painted");
  });

  test("a stroke goes outside, inside or astride the edge", () {
    for (final (position, outside, inside) in [
      (StrokePosition.outside, _blue, _red),
      (StrokePosition.inside, _white, _blue),
      (StrokePosition.center, _blue, _blue),
    ]) {
      final doc = _doc()
        ..setStyle(
          _with(
            _effect(EffectKind.stroke, size: 2).copyWith(position: position),
          ),
        );
      expect(
        (doc.pixel(5, 10), doc.pixel(6, 10)),
        (outside, inside),
        reason: position.name,
      );
    }
  });

  test("overlays color what the layer covers and nothing else", () {
    final doc = _doc()..setStyle(_with(_effect(EffectKind.colorOverlay)));
    expect((doc.pixel(8, 8), doc.pixel(2, 2)), (_blue, _white));
    doc.setStyle(
      _with(
        _effect(EffectKind.gradientOverlay).copyWith(
          color: _black,
          color2: _white,
        ),
      ),
    );
    // Upwards, from the first color to the second.
    expect(doc.pixel(8, 13) & 0xFF, lessThan(doc.pixel(8, 6) & 0xFF));
  });

  test("glows and inner shadows fade from the edge", () {
    final outer = _doc()
      ..setStyle(_with(_effect(EffectKind.outerGlow, size: 3)));
    expect(outer.pixel(5, 10), isNot(_white));
    expect(outer.pixel(8, 10), _red);
    final inner = _doc()
      ..setStyle(_with(_effect(EffectKind.innerGlow, size: 3)));
    expect(inner.pixel(6, 10), isNot(_red));
    expect((inner.pixel(10, 10), inner.pixel(5, 10)), (_red, _white));
    final shadow = _doc()
      ..setStyle(
        _with(_effect(EffectKind.innerShadow, color: _black, distance: 3)),
      );
    expect((shadow.pixel(8, 6), shadow.pixel(8, 13)), (_black, _red));
  });

  test("satin and bevel shade the inside", () {
    final satin = _doc()
      ..setStyle(
        _with(_effect(EffectKind.satin, size: 2, distance: 3, angle: 20)),
      );
    expect(satin.pixel(10, 10), isNot(_red));
    expect(satin.pixel(2, 2), _white);
    final bevel = _doc()
      ..setStyle(
        _with(
          _effect(
            EffectKind.bevel,
            color: _white,
            size: 3,
          ).copyWith(color2: _black),
        ),
      );
    int green(int y) => (bevel.pixel(10, y) >> 8) & 0xFF;
    expect(green(6), greaterThan(0), reason: "lit along the top");
    expect((bevel.pixel(10, 13) >> 16) & 0xFF, lessThan(0xFF));
  });

  test("an effect turned off changes nothing, and styles can be undone", () {
    final doc = _doc();
    final shadow = _effect(EffectKind.dropShadow, color: _black, distance: 3);
    doc.setStyle(_with(shadow));
    doc.setStyle(_with(shadow.copyWith(enabled: false)));
    expect(doc.pixel(8, 15), _white);
    doc.setStyle(_with(shadow).copyWith(visible: false));
    expect(doc.pixel(8, 15), _white);
    doc
      ..undo()
      ..undo();
    expect(doc.pixel(8, 15), _black);
    doc.undo();
    expect(doc.layers[1].style, isNull);
  });

  test("styles are drawn on a single layer, and merged into pixels", () {
    final single = BitmapDocument.filled(4, 4, _red)
      ..setStyle(_with(_effect(EffectKind.colorOverlay)));
    expect(single.pixel(1, 1), _blue);
    final doc = _doc()
      ..setStyle(_with(_effect(EffectKind.colorOverlay)))
      ..mergeDown();
    expect((doc.layers.single.style, doc.layerPixel(8, 8)), (null, _blue));
  });

  test("styles come back from a project file", () {
    final doc = _doc()
      ..setStyle(
        _with(
          _effect(EffectKind.stroke, size: 2).copyWith(
            position: StrokePosition.inside,
          ),
        ),
      );
    final file = SkinStudioFile(
      SkinProject(kind: SkinKind.classic, name: "test"),
      layers: {"main.bmp": doc.saveLayers()},
    );
    expect(file.version, 2);
    final read = SkinStudioFile.decode(file.encode())!;
    final other = BitmapDocument.filled(20, 20, _white, isPng: true);
    expect(other.loadLayers(read.layers["main.bmp"]!), isTrue);
    expect(other.layers[1].style, doc.layers[1].style);
    expect(other.pixel(6, 10), _blue);
  });

  test("drawing only near what a layer covers changes nothing", () {
    const side = 64;
    final pixels = Uint32List(side * side);
    for (var y = 20; y < 26; y++) {
      for (var x = 30; x < 37; x++) {
        pixels[y * side + x] = 0xFF336699;
      }
    }
    final style = LayerStyle({
      for (final kind in EffectKind.values) kind: LayerEffect.of(kind),
    });
    final near = drawStyle(style, pixels, null, side, side);
    final whole = drawStyleWhole(style, pixels, null, side, side);
    List<int> seen(Uint32List p) => [for (final c in p) c >>> 24 == 0 ? 0 : c];
    expect(seen(near.content), seen(whole.content));
    for (final (a, b) in [
      (near.behind, whole.behind),
      (near.over, whole.over),
    ]) {
      expect(a, hasLength(b.length));
      for (var i = 0; i < a.length; i++) {
        expect(seen(a[i].pixels), seen(b[i].pixels), reason: "pass $i");
      }
    }
  });

  test("numbers from a file are kept within reason", () {
    final style = LayerStyle.fromJson({
      "effects": {
        "dropShadow": {"size": 1e9, "distance": -5, "opacity": 7},
      },
    })!;
    final shadow = style.effects[EffectKind.dropShadow]!;
    expect((shadow.size, shadow.distance, shadow.opacity), (100, 0, 1));
  });
}
