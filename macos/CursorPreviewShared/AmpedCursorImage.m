#import "AmpedCursorImage.h"

#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static uint32_t Read32(const uint8_t* p) {
  return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 |
         (uint32_t)p[3] << 24;
}

/// Reads the XOR pixel index of a bottom-up DIB row at [x], for 1, 4 or 8
/// bits per pixel.
static uint32_t ReadIndexedPixel(const uint8_t* row, NSUInteger x,
                                 uint32_t bpp) {
  if (bpp == 8) return row[x];
  if (bpp == 4) return (row[x / 2] >> (x % 2 ? 0 : 4)) & 15;
  return (row[x / 8] >> (7 - x % 8)) & 1;
}

/// A device-independent bitmap of an icon or cursor entry: pixels bottom-up,
/// then a 1-bit transparency mask. The mask always wins — a set bit makes the
/// pixel transparent — and a 32-bit bitmap's own alpha fills the rest, with
/// an all-zero alpha read through the mask instead. A palette bitmap whose
/// mask is solid encodes an invert-video cursor: palette index 0 is the only
/// transparent pixel and every other pixel is opaque.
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

  // An invert-video cursor keeps its whole shape in the XOR image while its
  // AND mask stays solid.
  BOOL invertVideo = NO;
  if (bpp <= 8 && hasMask) {
    invertVideo = YES;
    for (int y = 0; y < height && invertVideo; y++) {
      const uint8_t* mask = dib + maskAt + maskRow * (height - 1 - y);
      for (int x = 0; x < width; x++) {
        if (!(mask[x / 8] >> (7 - x % 8) & 1)) {
          invertVideo = NO;
          break;
        }
      }
    }
  }

  uint8_t* out = calloc((size_t)width * height, 4);
  if (out == NULL) return NULL;
  for (int y = 0; y < height; y++) {
    const uint8_t* row = dib + pixelsAt + rowBytes * (height - 1 - y);
    const uint8_t* mask =
        hasMask ? dib + maskAt + maskRow * (height - 1 - y) : NULL;
    for (int x = 0; x < width; x++) {
      uint8_t b = 0, g = 0, r = 0, a = 255;
      if (invertVideo) {
        uint32_t index = ReadIndexedPixel(row, x, bpp);
        a = index != 0 && index < colors ? 255 : 0;
      } else {
        BOOL transparent = mask != NULL && (mask[x / 8] >> (7 - x % 8) & 1);
        if (transparent) {
          a = 0;
        } else if (bpp >= 24) {
          const uint8_t* px = row + x * (bpp / 8);
          b = px[0];
          g = px[1];
          r = px[2];
          if (bpp == 32) a = px[3] == 0 ? 255 : px[3];
        } else {
          uint32_t index = ReadIndexedPixel(row, x, bpp);
          if (index < colors) {
            const uint8_t* c = dib + paletteAt + index * 4;
            b = c[0];
            g = c[1];
            r = c[2];
          }
          // An out-of-range palette index reads as opaque black.
        }
      }
      uint8_t* o = out + ((size_t)y * width + x) * 4;
      o[0] = b;
      o[1] = g;
      o[2] = r;
      o[3] = a;
    }
  }
  // Premultiply.
  for (int i = 0; i < width * height; i++) {
    uint8_t* o = out + (size_t)i * 4;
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
    if (width > bestWidth) {
      bestWidth = width;
      best = i;
    }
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

/// Reads `count` little-endian 32-bit words from [data] at [range], or NULL
/// when the range is outside the data, empty or not a whole number of words.
static uint32_t* _Nullable CopyLE32s(NSData* data, NSRange range,
                                     size_t* count) {
  if (range.length == 0 || range.length % 4 != 0 ||
      range.location + range.length > data.length) {
    return NULL;
  }
  size_t n = range.length / 4;
  uint32_t* out = malloc(n * sizeof(uint32_t));
  if (out == NULL) return NULL;
  const uint8_t* p = data.bytes + range.location;
  for (size_t i = 0; i < n; i++) out[i] = Read32(p + i * 4);
  *count = n;
  return out;
}

/// Decodes every frame of a RIFF `ACON` file in play order. The `icon`
/// subchunks of the `fram` list are the frames, each a single-frame cursor
/// file; the `anih` header gives the default duration in 1/60ths of a second
/// (16ms when it reads 0); the `seq ` chunk the play order and the `rate`
/// chunk each play step's duration, also in 1/60ths.
static AmpedCursorFrame* _Nullable CreateAniFrames(NSData* data,
                                                   size_t* count) {
  const uint8_t* bytes = data.bytes;
  NSUInteger length = data.length;
  if (length < 12 || memcmp(bytes, "RIFF", 4) != 0 ||
      memcmp(bytes + 8, "ACON", 4) != 0) {
    return NULL;
  }
  NSTimeInterval base = 0.016;
  NSMutableArray<NSValue*>* ranges = [NSMutableArray array];
  uint32_t* seq = NULL;
  size_t seqCount = 0;
  uint32_t* rates = NULL;
  size_t rateCount = 0;

  NSUInteger pos = 12;
  while (pos + 8 <= length) {
    uint32_t size = Read32(bytes + pos + 4);
    NSUInteger body = pos + 8;
    if (body + size > length) break;
    if (memcmp(bytes + pos, "anih", 4) == 0) {
      if (size >= 36) {
        uint32_t dispRate = Read32(bytes + body + 28);
        if (dispRate > 0) base = dispRate / 60.0;
      }
    } else if (memcmp(bytes + pos, "LIST", 4) == 0 && size >= 4 &&
               memcmp(bytes + body, "fram", 4) == 0) {
      NSUInteger inner = body + 4;
      NSUInteger end = body + size;
      while (inner + 8 <= end) {
        uint32_t isize = Read32(bytes + inner + 4);
        NSUInteger ibody = inner + 8;
        if (ibody + isize > end) break;
        if (memcmp(bytes + inner, "icon", 4) == 0) {
          [ranges addObject:[NSValue valueWithRange:
                                    NSMakeRange(ibody, isize)]];
        }
        inner = ibody + isize + (isize & 1);
      }
    } else if (memcmp(bytes + pos, "icon", 4) == 0) {
      [ranges addObject:[NSValue valueWithRange:NSMakeRange(body, size)]];
    } else if (seq == NULL && memcmp(bytes + pos, "seq ", 4) == 0) {
      seq = CopyLE32s(data, NSMakeRange(body, size), &seqCount);
    } else if (rates == NULL && memcmp(bytes + pos, "rate", 4) == 0) {
      rates = CopyLE32s(data, NSMakeRange(body, size), &rateCount);
    }
    pos = body + size + (size & 1);
  }

  size_t frameCount = ranges.count;
  AmpedCursorFrame* frames =
      frameCount ? calloc(frameCount, sizeof(*frames)) : NULL;
  if (frameCount && frames == NULL) {
    free(seq);
    free(rates);
    return NULL;
  }
  size_t decoded = 0;
  for (; decoded < frameCount; decoded++) {
    NSRange range = [ranges[decoded] rangeValue];
    CGImageRef image = CreateFromIcon([data subdataWithRange:range]);
    if (image == NULL) break;
    frames[decoded] = (AmpedCursorFrame){image, 0};
  }
  if (decoded != frameCount) {
    for (size_t i = 0; i < decoded; i++) CGImageRelease(frames[i].image);
    free(frames);
    free(seq);
    free(rates);
    return NULL;
  }

  // Play step by step: step s shows frame seq[s] (or frame s without a seq
  // chunk) for rates[s] 1/60ths of a second. A step may show a frame another
  // step already showed, so each occurrence holds its own reference.
  BOOL useSeq = seq != NULL && seqCount > 0;
  size_t steps = useSeq ? seqCount : frameCount;
  AmpedCursorFrame* out = steps ? calloc(steps, sizeof(*out)) : NULL;
  if (steps && out == NULL) {
    for (size_t i = 0; i < frameCount; i++) CGImageRelease(frames[i].image);
    free(frames);
    free(seq);
    free(rates);
    return NULL;
  }
  size_t outCount = 0;
  for (size_t step = 0; step < steps; step++) {
    uint32_t index = useSeq ? seq[step] : (uint32_t)step;
    if (index >= frameCount) continue;
    NSTimeInterval duration = base;
    if (rates != NULL && step < rateCount && rates[step] > 0) {
      duration = rates[step] / 60.0;
    }
    CGImageRetain(frames[index].image);
    out[outCount++] = (AmpedCursorFrame){frames[index].image, duration};
  }
  for (size_t i = 0; i < frameCount; i++) CGImageRelease(frames[i].image);
  free(frames);
  free(seq);
  free(rates);
  if (outCount == 0) {
    free(out);
    return NULL;
  }
  if (count != NULL) *count = outCount;
  return out;
}

/// The seconds a frame of an animated Xcursor is shown when its chunk names
/// no delay (the chunk's delay is in milliseconds, and 0 means none): a tenth
/// of a second keeps a spinner readable.
static const NSTimeInterval kXcursorFrameDuration = 0.1;

/// The most frames an animated Xcursor contributes, a guard against
/// pathological files.
static const NSUInteger kXcursorMaxFrames = 256;

/// An Xcursor file: its image chunks grouped by nominal size. The largest
/// size that holds more than one image is an animation and plays its images
/// in file order; a file without a repeated size plays its biggest image.
static AmpedCursorFrame* _Nullable CreateXcursorFrames(NSData* data,
                                                       size_t* count) {
  const uint8_t* bytes = data.bytes;
  NSUInteger length = data.length;
  if (length < 16 || memcmp(bytes, "Xcur", 4) != 0) return NULL;
  uint32_t entries = Read32(bytes + 12);
  if (entries > (length - 16) / 12) return NULL;

  NSMutableDictionary<NSNumber*, NSMutableArray<NSNumber*>*>* bySize =
      [NSMutableDictionary dictionary];
  for (uint32_t i = 0; i < entries; i++) {
    const uint8_t* entry = bytes + 16 + (NSUInteger)i * 12;
    if (Read32(entry) != 0xfffd0002) continue;
    NSNumber* size = @(Read32(entry + 4));
    NSMutableArray<NSNumber*>* offsets = bySize[size];
    if (offsets == nil) {
      offsets = [NSMutableArray array];
      bySize[size] = offsets;
    }
    [offsets addObject:@(Read32(entry + 8))];
  }

  NSNumber* animated = nil;
  NSNumber* biggest = nil;
  for (NSNumber* size in bySize) {
    if (biggest == nil || [size compare:biggest] == NSOrderedDescending) {
      biggest = size;
    }
    if (bySize[size].count > 1 &&
        (animated == nil || [size compare:animated] == NSOrderedDescending)) {
      animated = size;
    }
  }
  NSNumber* chosen = animated ?: biggest;
  if (chosen == nil) return NULL;
  NSArray<NSNumber*>* offsets = bySize[chosen];
  if (offsets.count > kXcursorMaxFrames) {
    offsets = [offsets subarrayWithRange:NSMakeRange(0, kXcursorMaxFrames)];
  }

  size_t frameCount = offsets.count;
  AmpedCursorFrame* frames = calloc(frameCount, sizeof(*frames));
  if (frames == NULL) return NULL;
  size_t decoded = 0;
  for (NSNumber* offsetValue in offsets) {
    NSUInteger offset = offsetValue.unsignedIntegerValue;
    if (offset + 36 > length) break;
    const uint8_t* chunk = bytes + offset;
    uint32_t width = Read32(chunk + 16);
    uint32_t height = Read32(chunk + 20);
    if (width == 0 || height == 0 || width > 2048 || height > 2048 ||
        offset + 36 + (NSUInteger)width * height * 4 > length) {
      break;
    }
    // ARGB, premultiplied, little endian: BGRA in memory.
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(
        NULL, width, height, 8, width * 4, space,
        kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(space);
    if (context == NULL) break;
    memcpy(CGBitmapContextGetData(context), chunk + 36,
           (size_t)width * height * 4);
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    if (image == NULL) break;
    uint32_t delay = Read32(chunk + 32);
    NSTimeInterval duration =
        frameCount > 1 ? (delay > 0 ? delay / 1000.0 : kXcursorFrameDuration)
                       : 0;
    frames[decoded++] = (AmpedCursorFrame){image, duration};
  }
  if (decoded != frameCount) {
    for (size_t i = 0; i < decoded; i++) CGImageRelease(frames[i].image);
    free(frames);
    return NULL;
  }
  if (count != NULL) *count = frameCount;
  return frames;
}

CGImageRef _Nullable AmpedCreateCursorContentImage(
    CGImageRef _Nonnull image) {
  size_t width = CGImageGetWidth(image);
  size_t height = CGImageGetHeight(image);
  if (width == 0 || height == 0) return NULL;
  uint32_t* buf = calloc(width * height, 4);
  if (buf == NULL) return NULL;
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      buf, width, height, 8, width * 4, space,
      kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
  CGColorSpaceRelease(space);
  if (context == NULL) {
    free(buf);
    return NULL;
  }
  CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
  CGContextRelease(context);
  size_t minX = width;
  size_t minY = height;
  size_t maxX = 0;
  size_t maxY = 0;
  BOOL found = NO;
  for (size_t y = 0; y < height; y++) {
    for (size_t x = 0; x < width; x++) {
      if ((buf[y * width + x] >> 24) == 0) continue;
      found = YES;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  free(buf);
  if (!found || (minX == 0 && minY == 0 && maxX == width - 1 &&
                 maxY == height - 1)) {
    // Nothing to crop: keep the whole canvas.
    return (CGImageRef)CFRetain(image);
  }
  return CGImageCreateWithImageInRect(
      image,
      CGRectMake((CGFloat)minX, (CGFloat)minY, (CGFloat)(maxX - minX + 1),
                 (CGFloat)(maxY - minY + 1)));
}

AmpedCursorFrame* _Nullable AmpedCreateCursorFrames(NSData* _Nonnull data,
                                                    size_t* _Nullable count) {
  if (data.length < 4) return NULL;
  const uint8_t* bytes = data.bytes;
  if (memcmp(bytes, "RIFF", 4) == 0) return CreateAniFrames(data, count);
  if (memcmp(bytes, "Xcur", 4) == 0) return CreateXcursorFrames(data, count);
  CGImageRef image = CreateFromIcon(data);
  if (image == NULL) return NULL;
  AmpedCursorFrame* frames = calloc(1, sizeof(*frames));
  if (frames == NULL) {
    CGImageRelease(image);
    return NULL;
  }
  frames[0] = (AmpedCursorFrame){image, 0};
  if (count != NULL) *count = 1;
  return frames;
}

CGImageRef _Nullable AmpedCreateCursorImage(NSData* _Nonnull data) {
  size_t count = 0;
  AmpedCursorFrame* frames = AmpedCreateCursorFrames(data, &count);
  if (frames == NULL) return NULL;
  // The first frame's image passes to the caller; the rest are released.
  CGImageRef image = frames[0].image;
  for (size_t i = 1; i < count; i++) CGImageRelease(frames[i].image);
  free(frames);
  return image;
}

NSData* _Nullable AmpedCreateCursorPNG(NSData* _Nonnull data,
                                       CGSize* _Nullable size) {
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

NSArray<NSArray<NSString*>*>* _Nullable AmpedParseCursorScheme(
    NSData* _Nonnull data) {
  if (data.length == 0) return nil;
  NSString* text =
      [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
  if (text == nil) return nil;
  if ([text hasPrefix:@"\u{FEFF}"]) text = [text substringFromIndex:1];
  NSCharacterSet* spaces =
      [NSCharacterSet whitespaceAndNewlineCharacterSet];
  NSMutableArray<NSArray<NSString*>*>* entries = [NSMutableArray array];
  NSString* role = nil;
  for (NSString* raw in
       [text componentsSeparatedByCharactersInSet:
           [NSCharacterSet newlineCharacterSet]]) {
    NSString* line = [raw stringByTrimmingCharactersInSet:spaces];
    if (line.length == 0) continue;
    if ([line hasPrefix:@"["] && [line hasSuffix:@"]"]) {
      role = [[line substringWithRange:NSMakeRange(1, line.length - 2)]
          stringByTrimmingCharactersInSet:spaces];
      continue;
    }
    NSRange equals = [line rangeOfString:@"="];
    if (equals.location == NSNotFound || role.length == 0) continue;
    NSString* key = [[line substringToIndex:equals.location]
        stringByTrimmingCharactersInSet:spaces];
    if ([key caseInsensitiveCompare:@"Path"] != NSOrderedSame) continue;
    NSString* path = [[line substringFromIndex:equals.location + 1]
        stringByTrimmingCharactersInSet:spaces];
    if (path.length == 0) continue;
    NSUInteger at = [entries indexOfObjectPassingTest:
        ^BOOL(NSArray<NSString*>* entry, NSUInteger i, BOOL* stop) {
          return [entry[0] isEqualToString:role];
        }];
    NSArray<NSString*>* pair = @[ role, path ];
    if (at == NSNotFound) {
      [entries addObject:pair];
    } else {
      entries[at] = pair;
    }
  }
  return entries.count > 0 ? entries : nil;
}