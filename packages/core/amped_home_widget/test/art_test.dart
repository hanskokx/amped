import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_home_widget/amped_home_widget.dart";
import "package:flutter_test/flutter_test.dart";

import "pictures.dart";

Future<(int, int, double)> _measure(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  var sum = 0;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    sum += data.getUint8(i) + data.getUint8(i + 1) + data.getUint8(i + 2);
  }
  return (image.width, image.height, sum / (data.lengthInBytes / 4) / 3);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("a cover becomes a square and a darker blurred one", () async {
    final art = await renderHomeWidgetArt(
      await picture(width: 100, height: 50),
      fallback: await picture(),
    );
    final cover = await _measure(art.cover);
    final backdrop = await _measure(art.backdrop);
    expect((cover.$1, cover.$2), (384, 384));
    expect((backdrop.$1, backdrop.$2), (384, 384));
    expect(backdrop.$3, lessThan(cover.$3));
  });

  test("white text reads over the backdrop of a white cover", () async {
    final art = await renderHomeWidgetArt(
      await picture(color: 0xFFFFFFFF),
      fallback: await picture(),
    );
    expect((await _measure(art.backdrop)).$3, lessThan(95));
  });

  test("no picture, or one that won't decode, is the fallback", () async {
    final fallback = await picture(color: 0xFF2040FF);
    final none = await renderHomeWidgetArt(null, fallback: fallback);
    final bad = await renderHomeWidgetArt(
      Uint8List.fromList([1, 2, 3]),
      fallback: fallback,
    );
    expect(bad.cover, none.cover);
    expect(bad.backdrop, none.backdrop);
  });
}
