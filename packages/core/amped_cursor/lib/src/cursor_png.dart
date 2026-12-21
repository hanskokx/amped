import "dart:typed_data";

import "package:image/image.dart" as img;

import "cursor_limits.dart";
import "cursor_model.dart";
import "cursor_read.dart";

/// The PNG file signature.
const List<int> pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// Whether [bytes] begins with the PNG signature.
bool hasPngSignature(Uint8List bytes, [int offset = 0]) {
  if (bytes.length < offset + 8) return false;
  for (var i = 0; i < 8; i++) {
    if (bytes[offset + i] != pngSignature[i]) return false;
  }
  return true;
}

/// Decodes PNG [bytes] into a [CursorImage] with the hotspot at
/// ([hotspotX], [hotspotY]), kept inside the image. The size is checked from
/// the header before any pixels are made. Never throws.
CursorRead<CursorImage> cursorImageFromPng(
  Uint8List bytes, {
  int hotspotX = 0,
  int hotspotY = 0,
}) {
  try {
    return CursorReadSucceeded(
      decodePngImage(bytes, PixelBudget(), hotspotX, hotspotY),
    );
  } on CursorFailure catch (failure) {
    return CursorReadFailed(failure.problem);
  } on Object {
    return const CursorReadFailed(CursorProblem.malformed);
  }
}

/// Decodes PNG [bytes] against [budget]; throws a [CursorFailure].
CursorImage decodePngImage(
  Uint8List bytes,
  PixelBudget budget,
  int hotspotX,
  int hotspotY,
) {
  if (!hasPngSignature(bytes)) {
    throw const CursorFailure(CursorProblem.notACursor);
  }
  if (bytes.length < 24) throw const CursorFailure(CursorProblem.truncated);
  final header = ByteData.sublistView(bytes);
  final width = header.getUint32(16);
  final height = header.getUint32(20);
  if (width < 1 || height < 1) {
    throw const CursorFailure(CursorProblem.malformed);
  }
  if (width > CursorLimits.maxDimension || height > CursorLimits.maxDimension) {
    throw const CursorFailure(CursorProblem.tooLarge);
  }
  if (!budget.take(width * height)) {
    throw const CursorFailure(CursorProblem.tooLarge);
  }
  final decoded = img.PngDecoder().decode(bytes);
  if (decoded == null || decoded.width != width || decoded.height != height) {
    throw const CursorFailure(CursorProblem.malformed);
  }
  final rgba = Uint8List(width * height * 4);
  final hasAlpha = decoded.hasAlpha;
  var i = 0;
  for (final pixel in decoded) {
    rgba[i++] = (pixel.rNormalized * 255).round();
    rgba[i++] = (pixel.gNormalized * 255).round();
    rgba[i++] = (pixel.bNormalized * 255).round();
    rgba[i++] = hasAlpha ? (pixel.aNormalized * 255).round() : 255;
  }
  return CursorImage(
    width: width,
    height: height,
    rgba: rgba,
    hotspotX: hotspotX.clamp(0, width - 1),
    hotspotY: hotspotY.clamp(0, height - 1),
  );
}

/// Encodes [image] as PNG (the hotspot is not part of a PNG).
Uint8List cursorImageToPng(CursorImage image) {
  final copy = Uint8List.fromList(image.rgba);
  final picture = img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: copy.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodePng(picture));
}

/// An animation from PNG frames, in order, each with the hotspot
/// ([hotspotX], [hotspotY]) and [jiffies] (1/60 s) on screen. Fails with the
/// first frame's problem. Never throws.
CursorRead<AnimatedCursor> animatedCursorFromPngs(
  List<Uint8List> pngs, {
  int hotspotX = 0,
  int hotspotY = 0,
  int jiffies = 6,
}) {
  if (pngs.isEmpty || pngs.length > CursorLimits.maxFrames) {
    return const CursorReadFailed(CursorProblem.tooManyFrames);
  }
  final frames = <CursorFrame>[];
  for (final png in pngs) {
    switch (cursorImageFromPng(png, hotspotX: hotspotX, hotspotY: hotspotY)) {
      case CursorReadSucceeded(:final value):
        frames.add(CursorFrame.single(value));
      case CursorReadFailed(:final problem):
        return CursorReadFailed(problem);
    }
  }
  return CursorReadSucceeded(AnimatedCursor.uniform(frames, jiffies: jiffies));
}

/// The largest image of every frame, as PNG, in frame order.
List<Uint8List> animatedCursorToPngs(AnimatedCursor cursor) => [
  for (final frame in cursor.frames) cursorImageToPng(frame.largest),
];
