import "dart:typed_data";
import "dart:ui" as ui;

/// A PNG of one [color].
Future<Uint8List> picture({
  int width = 32,
  int height = 32,
  int color = 0xFFEEDDCC,
}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = ui.Color(color),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}
