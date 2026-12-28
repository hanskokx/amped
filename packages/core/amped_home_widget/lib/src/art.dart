import "dart:typed_data";
import "dart:ui" as ui;

/// The two pictures the home widgets draw, as PNGs.
class HomeWidgetArt {
  const HomeWidgetArt({required this.cover, required this.backdrop});

  /// The cover, square.
  final Uint8List cover;

  /// The cover blurred and darkened, to write over.
  final Uint8List backdrop;
}

/// How many pixels a side the pictures are.
const int _side = 384;

/// The pictures of [cover], or of [fallback] when there is none or it won't
/// decode.
Future<HomeWidgetArt> renderHomeWidgetArt(
  Uint8List? cover, {
  required Uint8List fallback,
}) async {
  final image = await _decode(cover) ?? (await _decode(fallback))!;
  try {
    return HomeWidgetArt(
      cover: await _draw(image),
      backdrop: await _draw(image, blurred: true),
    );
  } finally {
    image.dispose();
  }
}

Future<ui.Image?> _decode(Uint8List? bytes) async {
  if (bytes == null || bytes.isEmpty) return null;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } on Object {
    // Not a picture this device can read.
    return null;
  }
}

Future<Uint8List> _draw(ui.Image image, {bool blurred = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final bounds = ui.Rect.fromLTWH(0, 0, _side.toDouble(), _side.toDouble());
  final shortest = (image.width < image.height ? image.width : image.height)
      .toDouble();
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
  if (blurred) {
    paint.imageFilter = ui.ImageFilter.blur(
      sigmaX: 18,
      sigmaY: 18,
      tileMode: ui.TileMode.clamp,
    );
  }
  canvas
    ..clipRect(bounds)
    ..drawImageRect(
      image,
      ui.Rect.fromCenter(
        center: ui.Offset(image.width / 2, image.height / 2),
        width: shortest,
        height: shortest,
      ),
      bounds,
      paint,
    );
  if (blurred) {
    canvas.drawRect(bounds, ui.Paint()..color = const ui.Color(0xA6000000));
  }
  final picture = recorder.endRecording();
  final drawn = await picture.toImage(_side, _side);
  picture.dispose();
  final data = await drawn.toByteData(format: ui.ImageByteFormat.png);
  drawn.dispose();
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
