#import "AmpedCursorImage.h"

#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static uint32_t Read32(const uint8_t* p) {
  return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 |
         (uint32_t)p[3] << 24;
}

/// A device-independent bitmap of an icon or cursor entry: pixels bottom-up,
/// then a 1-bit transparency mask when the pixels carry no alpha.
static CGImageRef CreateFromDib(const uint8_t* dib, NSUInteger length) {
  if (length < 40 || Read32(dib) < 40) return NULL;
  uint32_t headerSize = Read32(dib);
  int32_t width = (int32_t)Read32(dib + 4);
  int32_t height = (int32_t)Read32(dib + 8) / 2;
  uint32_t bpp = dib[14] | dib[15] << 8;
  uint32_t compression = Read32(dib + 16);
  uint32_t colors = Read32(dib + 32);
  if (width <= 0 || height <= 0 || width > 1024 || height > 1024 ||
      compression != 0) {
    return NULL;
  }
  if (bpp != 1 && bpp != 4 && bpp != 8 && bpp != 24 && bpp != 32) return NULL;
  if (bpp <= 8 && colors == 0) colors = 1u << bpp;
  if (bpp > 8) colors = 0;
  NSUInteger paletteAt = headerSize;
  NSUInteger pixelsAt = paletteAt + (NSUInteger)colors * 4;
  NSUInteger rowBytes = (((NSUInteger)width * bpp + 31) / 32) * 4;
  NSUInteger maskRow = (((NSUInteger)width + 31) / 32) * 4;
  NSUInteger maskAt = pixelsAt + rowBytes * height;
  if (maskAt > length) return NULL;
  BOOL hasMask = maskAt + maskRow * height <= length;

  uint8_t* out = calloc((size_t)width * height, 4);
  if (out == NULL) return NULL;
  BOOL anyAlpha = NO;
  for (int y = 0; y < height; y++) {
    const uint8_t* row = dib + pixelsAt + rowBytes * (height - 1 - y);
    const uint8_t* mask = dib + maskAt + maskRow * (height - 1 - y);
    for (int x = 0; x < width; x++) {
      uint8_t b, g, r, a = 255;
      if (bpp == 32 || bpp == 24) {
        const uint8_t* px = row + x * (bpp / 8);
        b = px[0]; g = px[1]; r = px[2];
        if (bpp == 32) { a = px[3]; if (a != 0) anyAlpha = YES; }
      } else {
        uint32_t index = bpp == 8 ? row[x]
                       : bpp == 4 ? (row[x / 2] >> (x % 2 ? 0 : 4)) & 15
                                  : (row[x / 8] >> (7 - x % 8)) & 1;
        if (index >= colors) index = 0;
        const uint8_t* c = dib + paletteAt + index * 4;
        b = c[0]; g = c[1]; r = c[2];
      }
      uint8_t* o = out + ((size_t)y * width + x) * 4;
      o[0] = b; o[1] = g; o[2] = r; o[3] = a;
      if (bpp != 32 && hasMask && (mask[x / 8] >> (7 - x % 8) & 1)) o[3] = 0;
    }
  }
  // A 32-bit bitmap whose alpha is all zero relies on the mask instead.
  BOOL useMask = bpp == 32 && !anyAlpha;
  for (int i = 0; i < width * height; i++) {
    uint8_t* o = out + (size_t)i * 4;
    if (useMask) {
      int y = i / width, x = i % width;
      const uint8_t* mask = dib + maskAt + maskRow * (height - 1 - y);
      o[3] = hasMask && (mask[x / 8] >> (7 - x % 8) & 1) ? 0 : 255;
    }
    // Premultiply.
    for (int c = 0; c < 3; c++) o[c] = (uint8_t)(o[c] * o[3] / 255);
  }
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      out, width, height, 8, (size_t)width * 4, space,
      kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
  CGColorSpaceRelease(space);
  CGImageRef image = context ? CGBitmapContextCreateImage(context) : NULL;
  CGContextRelease(context);
  free(out);
  return image;
}

/// An icon or cursor file: its biggest entry, a PNG or a bitmap.
static CGImageRef CreateFromIcon(NSData* data) {
  const uint8_t* bytes = data.bytes;
  NSUInteger length = data.length;
  if (length < 22 || bytes[0] != 0 || bytes[1] != 0 ||
      (bytes[2] != 1 && bytes[2] != 2) || bytes[3] != 0) {
    return NULL;
  }
  NSUInteger count = bytes[4] | bytes[5] << 8;
  if (count == 0 || 6 + count * 16 > length) return NULL;
  NSUInteger best = 0;
  NSUInteger bestWidth = 0;
  for (NSUInteger i = 0; i < count; i++) {
    NSUInteger width = bytes[6 + i * 16] ?: 256;
    if (width > bestWidth) { bestWidth = width; best = i; }
  }
  const uint8_t* entry = bytes + 6 + best * 16;
  NSUInteger size = Read32(entry + 8);
  NSUInteger offset = Read32(entry + 12);
  if (offset > length || size > length - offset) return NULL;
  const uint8_t* image = bytes + offset;
  if (size >= 8 && memcmp(image, "\x89PNG", 4) == 0) {
    CGImageSourceRef source = CGImageSourceCreateWithData(
        (__bridge CFDataRef)[data subdataWithRange:NSMakeRange(offset, size)],
        NULL);
    if (source == NULL) return NULL;
    CGImageRef result = CGImageSourceCreateImageAtIndex(source, 0, NULL);
    CFRelease(source);
    return result;
  }
  return CreateFromDib(image, size);
}

/// A RIFF `ACON` file: the first `icon` chunk holds a complete cursor file.
static CGImageRef CreateFromAni(NSData* data) {
  const uint8_t* bytes = data.bytes;
  NSUInteger length = data.length;
  if (length < 12 || memcmp(bytes, "RIFF", 4) != 0 ||
      memcmp(bytes + 8, "ACON", 4) != 0) {
    return NULL;
  }
  CGImageRef found = NULL;
  NSUInteger pos = 12;
  while (found == NULL && pos + 8 <= length) {
    uint32_t size = Read32(bytes + pos + 4);
    NSUInteger body = pos + 8;
    if (memcmp(bytes + pos, "LIST", 4) == 0 && body + 4 <= length) {
      // Descend into the list, past its type.
      pos = body + 4;
      continue;
    }
    if (memcmp(bytes + pos, "icon", 4) == 0 && body + size <= length) {
      found = CreateFromIcon([data subdataWithRange:NSMakeRange(body, size)]);
    }
    pos = body + size + (size & 1);
  }
  return found;
}

/// An Xcursor file: the image chunk of the biggest nominal size.
static CGImageRef CreateFromXcursor(NSData* data) {
  const uint8_t* bytes = data.bytes;
  NSUInteger length = data.length;
  if (length < 16 || memcmp(bytes, "Xcur", 4) != 0) return NULL;
  uint32_t count = Read32(bytes + 12);
  if (count > (length - 16) / 12) return NULL;
  uint32_t bestSize = 0;
  uint32_t bestPos = 0;
  for (uint32_t i = 0; i < count; i++) {
    const uint8_t* entry = bytes + 16 + i * 12;
    if (Read32(entry) != 0xfffd0002) continue;
    uint32_t nominal = Read32(entry + 4);
    if (bestPos == 0 || nominal > bestSize) {
      bestSize = nominal;
      bestPos = Read32(entry + 8);
    }
  }
  if (bestPos == 0 || (NSUInteger)bestPos + 36 > length) return NULL;
  const uint8_t* chunk = bytes + bestPos;
  uint32_t width = Read32(chunk + 16);
  uint32_t height = Read32(chunk + 20);
  if (width == 0 || height == 0 || width > 2048 || height > 2048) return NULL;
  if ((NSUInteger)bestPos + 36 + (NSUInteger)width * height * 4 > length) {
    return NULL;
  }
  // ARGB, premultiplied, little endian: BGRA in memory.
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      NULL, width, height, 8, width * 4, space,
      kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
  CGColorSpaceRelease(space);
  if (context == NULL) return NULL;
  memcpy(CGBitmapContextGetData(context), chunk + 36,
         (size_t)width * height * 4);
  CGImageRef image = CGBitmapContextCreateImage(context);
  CGContextRelease(context);
  return image;
}

CGImageRef AmpedCreateCursorImage(NSData* data) {
  if (data.length < 4) return NULL;
  const uint8_t* bytes = data.bytes;
  if (memcmp(bytes, "Xcur", 4) == 0) return CreateFromXcursor(data);
  if (memcmp(bytes, "RIFF", 4) == 0) return CreateFromAni(data);
  return CreateFromIcon(data);
}

NSData* AmpedCreateCursorPNG(NSData* data, CGSize* size) {
  CGImageRef image = AmpedCreateCursorImage(data);
  if (image == NULL) return nil;
  if (size != NULL) {
    *size = CGSizeMake(CGImageGetWidth(image), CGImageGetHeight(image));
  }
  NSMutableData* out = [NSMutableData data];
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)out, (__bridge CFStringRef)UTTypePNG.identifier,
      1, NULL);
  CGImageDestinationAddImage(destination, image, NULL);
  BOOL ok = CGImageDestinationFinalize(destination);
  CFRelease(destination);
  CGImageRelease(image);
  return ok ? out : nil;
}
