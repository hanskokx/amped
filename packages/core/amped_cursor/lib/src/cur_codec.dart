import "dart:typed_data";

import "cursor_limits.dart";
import "cursor_model.dart";
import "cursor_png.dart";
import "cursor_read.dart";

/// How [writeCur] stores each image.
enum CurEncoding {
  /// A 32-bit DIB with an AND mask: read by every cursor reader, old ones
  /// included. The default.
  bmp,

  /// An embedded PNG: smaller, and read by Windows Vista and later and by
  /// most current readers.
  png,
}

/// Reads a `.cur` file: its images with their hotspots. Handles DIB images
/// (1, 4, 8, 24 and 32 bits, with the AND mask) and embedded PNG images.
/// Never throws.
CursorRead<CursorFrame> readCur(Uint8List bytes) {
  try {
    if (bytes.length > CursorLimits.maxFileBytes) {
      return const CursorReadFailed(CursorProblem.tooLarge);
    }
    return CursorReadSucceeded(readCurFrame(bytes, PixelBudget()));
  } on CursorFailure catch (failure) {
    return CursorReadFailed(failure.problem);
  } on Object {
    return const CursorReadFailed(CursorProblem.malformed);
  }
}

/// Reads a `.cur` against [budget]; throws a [CursorFailure].
CursorFrame readCurFrame(Uint8List bytes, PixelBudget budget) {
  if (bytes.length < 6) throw const CursorFailure(CursorProblem.truncated);
  final data = ByteData.sublistView(bytes);
  if (data.getUint16(0, Endian.little) != 0 ||
      data.getUint16(2, Endian.little) != 2) {
    throw const CursorFailure(CursorProblem.notACursor);
  }
  final count = data.getUint16(4, Endian.little);
  if (count == 0 || count > CursorLimits.maxImagesPerFrame) {
    throw const CursorFailure(CursorProblem.tooManyFrames);
  }
  if (bytes.length < 6 + count * 16) {
    throw const CursorFailure(CursorProblem.truncated);
  }
  final images = <CursorImage>[];
  for (var i = 0; i < count; i++) {
    final entry = 6 + i * 16;
    final hotspotX = data.getUint16(entry + 4, Endian.little);
    final hotspotY = data.getUint16(entry + 6, Endian.little);
    final size = data.getUint32(entry + 8, Endian.little);
    final offset = data.getUint32(entry + 12, Endian.little);
    if (size == 0 || offset < 6 + count * 16) {
      throw const CursorFailure(CursorProblem.malformed);
    }
    if (offset + size > bytes.length) {
      throw const CursorFailure(CursorProblem.truncated);
    }
    final payload = Uint8List.sublistView(bytes, offset, offset + size);
    images.add(
      hasPngSignature(payload)
          ? decodePngImage(payload, budget, hotspotX, hotspotY)
          : _decodeDib(payload, budget, hotspotX, hotspotY),
    );
  }
  return CursorFrame(images);
}

CursorImage _decodeDib(
  Uint8List dib,
  PixelBudget budget,
  int hotspotX,
  int hotspotY,
) {
  if (dib.length < 40) throw const CursorFailure(CursorProblem.truncated);
  final data = ByteData.sublistView(dib);
  final headerSize = data.getUint32(0, Endian.little);
  if (headerSize < 40 || headerSize > dib.length) {
    throw const CursorFailure(CursorProblem.unsupported);
  }
  final width = data.getInt32(4, Endian.little);
  final rawHeight = data.getInt32(8, Endian.little);
  final bpp = data.getUint16(14, Endian.little);
  final compression = data.getUint32(16, Endian.little);
  final colorsUsed = data.getUint32(32, Endian.little);

  if (compression != 0 && !(compression == 3 && bpp == 32)) {
    throw const CursorFailure(CursorProblem.unsupported);
  }
  if (bpp != 1 && bpp != 4 && bpp != 8 && bpp != 24 && bpp != 32) {
    throw const CursorFailure(CursorProblem.unsupported);
  }
  // The header's height counts the XOR bitmap and the AND mask.
  final topDown = rawHeight < 0;
  final height = rawHeight.abs() ~/ 2;
  if (width < 1 || height < 1) {
    throw const CursorFailure(CursorProblem.malformed);
  }
  if (width > CursorLimits.maxDimension || height > CursorLimits.maxDimension) {
    throw const CursorFailure(CursorProblem.tooLarge);
  }
  if (!budget.take(width * height)) {
    throw const CursorFailure(CursorProblem.tooLarge);
  }

  var cursor = headerSize;
  if (compression == 3 && headerSize == 40) cursor += 12;
  var paletteCount = 0;
  if (bpp <= 8) {
    paletteCount = colorsUsed == 0 ? 1 << bpp : colorsUsed;
    if (paletteCount > 1 << bpp) {
      throw const CursorFailure(CursorProblem.malformed);
    }
  }
  final paletteStart = cursor;
  cursor += paletteCount * 4;
  final xorStride = ((width * bpp + 31) ~/ 32) * 4;
  final maskStride = ((width + 31) ~/ 32) * 4;
  final xorStart = cursor;
  final maskStart = xorStart + xorStride * height;
  if (maskStart > dib.length) {
    throw const CursorFailure(CursorProblem.truncated);
  }
  // A file whose mask is cut off is read as opaque rather than refused.
  final hasMask = maskStart + maskStride * height <= dib.length;

  int rowOf(int y) => topDown ? y : height - 1 - y;

  final rgba = Uint8List(width * height * 4);
  var anyAlpha = false;
  for (var y = 0; y < height; y++) {
    final row = xorStart + rowOf(y) * xorStride;
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 4;
      switch (bpp) {
        case 32:
          rgba[o] = dib[row + x * 4 + 2];
          rgba[o + 1] = dib[row + x * 4 + 1];
          rgba[o + 2] = dib[row + x * 4];
          rgba[o + 3] = dib[row + x * 4 + 3];
          if (rgba[o + 3] != 0) anyAlpha = true;
        case 24:
          rgba[o] = dib[row + x * 3 + 2];
          rgba[o + 1] = dib[row + x * 3 + 1];
          rgba[o + 2] = dib[row + x * 3];
          rgba[o + 3] = 255;
        default:
          final bit = x * bpp;
          final byte = dib[row + (bit >> 3)];
          final index = (byte >> (8 - bpp - (bit & 7))) & ((1 << bpp) - 1);
          if (index >= paletteCount) {
            rgba[o + 3] = 255;
          } else {
            final p = paletteStart + index * 4;
            rgba[o] = dib[p + 2];
            rgba[o + 1] = dib[p + 1];
            rgba[o + 2] = dib[p];
            rgba[o + 3] = 255;
          }
      }
    }
  }
  if (!(bpp == 32 && anyAlpha)) {
    // No usable alpha: the AND mask says which pixels are see-through.
    for (var y = 0; y < height; y++) {
      final row = maskStart + rowOf(y) * maskStride;
      for (var x = 0; x < width; x++) {
        final o = (y * width + x) * 4;
        final transparent =
            hasMask && (dib[row + (x >> 3)] >> (7 - (x & 7))) & 1 == 1;
        rgba[o + 3] = transparent ? 0 : 255;
      }
    }
  }
  return CursorImage(
    width: width,
    height: height,
    rgba: rgba,
    hotspotX: hotspotX.clamp(0, width - 1),
    hotspotY: hotspotY.clamp(0, height - 1),
  );
}

/// Writes [frame] as a `.cur` file, one directory entry for each image.
Uint8List writeCur(
  CursorFrame frame, {
  CurEncoding encoding = CurEncoding.bmp,
}) {
  final payloads = [
    for (final image in frame.images)
      encoding == CurEncoding.png ? cursorImageToPng(image) : _encodeDib(image),
  ];
  final headerLength = 6 + frame.images.length * 16;
  final total = payloads.fold(headerLength, (sum, p) => sum + p.length);
  final out = Uint8List(total);
  final data = ByteData.sublistView(out)
    ..setUint16(2, 2, Endian.little)
    ..setUint16(4, frame.images.length, Endian.little);
  var offset = headerLength;
  for (var i = 0; i < payloads.length; i++) {
    final image = frame.images[i];
    final entry = 6 + i * 16;
    out[entry] = image.width == 256 ? 0 : image.width;
    out[entry + 1] = image.height == 256 ? 0 : image.height;
    data
      ..setUint16(entry + 4, image.hotspotX, Endian.little)
      ..setUint16(entry + 6, image.hotspotY, Endian.little)
      ..setUint32(entry + 8, payloads[i].length, Endian.little)
      ..setUint32(entry + 12, offset, Endian.little);
    out.setRange(offset, offset + payloads[i].length, payloads[i]);
    offset += payloads[i].length;
  }
  return out;
}

Uint8List _encodeDib(CursorImage image) {
  final w = image.width;
  final h = image.height;
  final xorLength = w * h * 4;
  final maskStride = ((w + 31) ~/ 32) * 4;
  final out = Uint8List(40 + xorLength + maskStride * h);
  ByteData.sublistView(out)
    ..setUint32(0, 40, Endian.little)
    ..setInt32(4, w, Endian.little)
    ..setInt32(8, h * 2, Endian.little)
    ..setUint16(12, 1, Endian.little)
    ..setUint16(14, 32, Endian.little)
    ..setUint32(20, xorLength + maskStride * h, Endian.little);
  for (var y = 0; y < h; y++) {
    final destRow = h - 1 - y;
    for (var x = 0; x < w; x++) {
      final s = (y * w + x) * 4;
      final d = 40 + (destRow * w + x) * 4;
      out[d] = image.rgba[s + 2];
      out[d + 1] = image.rgba[s + 1];
      out[d + 2] = image.rgba[s];
      out[d + 3] = image.rgba[s + 3];
      if (image.rgba[s + 3] == 0) {
        out[40 + xorLength + destRow * maskStride + (x >> 3)] |=
            0x80 >> (x & 7);
      }
    }
  }
  return out;
}
