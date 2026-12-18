#import "PreviewProvider.h"

#import <CoreText/CoreText.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import "AmpedCursorImage.h"

/// A still preview is rendered at least this many pixels on its longest
/// side. Quick Look scales the preview to its window, so a small image
/// would be smoothed into a blur while a large one only shrinks.
static const CGFloat kStillPixelSide = 1024;
/// An animated preview is rendered at least this many pixels on its longest
/// side.
static const CGFloat kAnimationPixelSide = 512;
/// The longest side of one cell of a cursor-scheme preview grid, in points.
static const CGFloat kSchemeCellSide = 128;
/// The most columns of a cursor-scheme preview grid.
static const NSUInteger kSchemeMaxColumns = 4;

/// Releases every frame's image and the frame array itself.
static void ReleaseFrames(AmpedCursorFrame* _Nonnull frames, size_t count) {
  for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
  free(frames);
}

/// Encodes one image as PNG data.
static NSData* _Nullable CreatePNG(CGImageRef image) {
  NSMutableData* out = [NSMutableData data];
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)out,
      (__bridge CFStringRef)UTTypePNG.identifier, 1, NULL);
  if (destination == NULL) return nil;
  CGImageDestinationAddImage(destination, image, NULL);
  BOOL ok = CGImageDestinationFinalize(destination);
  CFRelease(destination);
  return ok ? out : nil;
}

/// Encodes [image] as PNG, stretched to [width]x[height] pixels: pixel for
/// pixel when growing, smoothly when shrinking.
static NSData* _Nullable CreateScaledPNG(CGImageRef image, size_t width,
                                         size_t height) {
  if (width == 0 || height == 0) return nil;
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      NULL, width, height, 8, width * 4, space,
      kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
  CGColorSpaceRelease(space);
  if (context == NULL) return nil;
  CGContextSetInterpolationQuality(
      context, (CGFloat)width / (CGFloat)CGImageGetWidth(image) >= 1
          ? kCGInterpolationNone
          : kCGInterpolationHigh);
  CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
  CGImageRef scaled = CGBitmapContextCreateImage(context);
  CGContextRelease(context);
  NSData* png = scaled == NULL ? nil : CreatePNG(scaled);
  if (scaled != NULL) CGImageRelease(scaled);
  return png;
}

/// Feeds [length] bytes into the running PNG CRC-32 [crc] and returns the
/// updated state; the table the bytes are fed through is built on first use.
static uint32_t PNGCRC32Update(uint32_t crc, const uint8_t* _Nullable bytes,
                               size_t length) {
  static uint32_t table[256];
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    for (uint32_t i = 0; i < 256; i++) {
      uint32_t c = i;
      for (int k = 0; k < 8; k++) {
        c = (c & 1) ? 0xedb88320u ^ (c >> 1) : c >> 1;
      }
      table[i] = c;
    }
  });
  for (size_t i = 0; i < length; i++) {
    crc = table[(crc ^ bytes[i]) & 0xff] ^ (crc >> 8);
  }
  return crc;
}

/// Appends one PNG chunk: the big-endian length, the type, [data] and the
/// CRC over type and data. The CRC is fed in two steps, so a chunk as large
/// as a frame's image data never needs a copy of its own bytes.
static void AppendPNGChunk(NSMutableData* _Nonnull out,
                           const char* _Nonnull type,
                           const uint8_t* _Nonnull data,
                           size_t length) {
  uint8_t header[8];
  uint32_t lengthBE = CFSwapInt32HostToBig((uint32_t)length);
  memcpy(header, &lengthBE, 4);
  memcpy(header + 4, type, 4);
  [out appendBytes:header length:sizeof(header)];
  if (length > 0) [out appendBytes:data length:length];
  uint32_t crc = 0xffffffffu;
  crc = PNGCRC32Update(crc, (const uint8_t*)type, 4);
  if (length > 0) crc = PNGCRC32Update(crc, data, length);
  uint32_t crcBE = CFSwapInt32HostToBig(crc ^ 0xffffffffu);
  [out appendBytes:&crcBE length:sizeof(crcBE)];
}

/// Appends one big-endian 32-bit integer to [out].
static void AppendU32(NSMutableData* _Nonnull out, uint32_t value) {
  uint32_t be = CFSwapInt32HostToBig(value);
  [out appendBytes:&be length:sizeof(be)];
}

/// Appends one big-endian 16-bit integer to [out].
static void AppendU16(NSMutableData* _Nonnull out, uint16_t value) {
  uint16_t be = CFSwapInt16HostToBig(value);
  [out appendBytes:&be length:sizeof(be)];
}

/// Copies the IHDR payload and the concatenated IDAT payloads out of the PNG
/// [png], into [ihdr] and [idat]. Returns NO when the data is not a PNG.
static BOOL ParsePNGData(NSData* _Nonnull png,
                         NSData* _Nullable* _Nonnull ihdr,
                         NSMutableData* _Nonnull idat) {
  const uint8_t* bytes = (const uint8_t*)png.bytes;
  if (png.length < 8 || memcmp(bytes, "\x89PNG", 4) != 0) return NO;
  size_t i = 8;
  while (i + 8 <= png.length) {
    uint32_t length;
    memcpy(&length, bytes + i, 4);
    length = CFSwapInt32BigToHost(length);
    if (i + 12 + (size_t)length > png.length) return NO;
    const char* type = (const char*)(bytes + i + 4);
    const uint8_t* data = bytes + i + 8;
    if (memcmp(type, "IHDR", 4) == 0 && ihdr != NULL) {
      *ihdr = [NSData dataWithBytes:data length:length];
    } else if (memcmp(type, "IDAT", 4) == 0) {
      [idat appendBytes:data length:length];
    }
    i += 12 + (size_t)length;
    if (memcmp(type, "IEND", 4) == 0) break;
  }
  return ihdr != NULL && *ihdr != nil && idat.length > 0;
}

/// Encodes the frames as one looping APNG, each frame upscaled to be seen
/// and shown for its own duration. Quick Look only animates an APNG it reads
/// from a file, never one handed over as reply data, so the caller delivers
/// the encoded file by URL; ImageIO writes no APNG, so the frames are
/// PNG-encoded alone and
/// the chunks are assembled by hand: the first frame's data is the
/// animation's default image in an IDAT chunk, every later frame's data is
/// an fdAT chunk, and one counter numbers all the sequence-carrying chunks.
/// Frames smaller than the biggest one are drawn at the top left of the
/// animation's canvas. Returns nil when encoding fails; [size] receives the
/// animation's pixel size.
static NSData* _Nullable CreateAnimatedAPNG(AmpedCursorFrame* _Nonnull frames,
                                            size_t count,
                                            CGSize* _Nullable size) {
  size_t width = 0;
  size_t height = 0;
  for (size_t i = 0; i < count; i++) {
    width = MAX(width, CGImageGetWidth(frames[i].image));
    height = MAX(height, CGImageGetHeight(frames[i].image));
  }
  if (width == 0 || height == 0) return nil;
  CGFloat scale =
      MAX(1, floor(kAnimationPixelSide / MAX(width, height)));
  size_t pixelWidth = (size_t)round(width * scale);
  size_t pixelHeight = (size_t)round(height * scale);

  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      NULL, pixelWidth, pixelHeight, 8, pixelWidth * 4, space,
      kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
  CGColorSpaceRelease(space);
  if (context == NULL) return nil;
  CGContextSetInterpolationQuality(
      context, scale >= 1 ? kCGInterpolationNone : kCGInterpolationHigh);

  NSMutableData* out = [NSMutableData data];
  static const uint8_t signature[8] = {
      0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n'};
  // One counter numbers every sequence-carrying chunk — each frame's fcTL
  // and, for the frames after the first, its fdAT — in the order they are
  // written, so the frames stay in sequence.
  uint32_t sequence = 0;
  for (size_t i = 0; i < count; i++) {
    CGContextClearRect(context, CGRectMake(0, 0, pixelWidth, pixelHeight));
    CGFloat frameWidth = CGImageGetWidth(frames[i].image) * scale;
    CGFloat frameHeight = CGImageGetHeight(frames[i].image) * scale;
    CGContextDrawImage(context, CGRectMake(0, 0, frameWidth, frameHeight),
                       frames[i].image);
    CGImageRef canvas = CGBitmapContextCreateImage(context);
    NSData* png = canvas == NULL ? nil : CreatePNG(canvas);
    if (canvas != NULL) CGImageRelease(canvas);
    if (png == nil) {
      CGContextRelease(context);
      return nil;
    }
    NSData* frameIHDR = nil;
    NSMutableData* idat = [NSMutableData data];
    if (!ParsePNGData(png, &frameIHDR, idat)) {
      CGContextRelease(context);
      return nil;
    }
    if (i == 0) {
      [out appendBytes:signature length:sizeof(signature)];
      AppendPNGChunk(out, "IHDR", frameIHDR.bytes, frameIHDR.length);
      // The animation header: [count] frames, played forever.
      NSMutableData* actl = [NSMutableData data];
      AppendU32(actl, (uint32_t)count);
      AppendU32(actl, 0);
      AppendPNGChunk(out, "acTL", actl.bytes, actl.length);
    }
    // The frame header: its place in the sequence, the full canvas, no
    // offset, its own duration, no dispose, plain overwrite.
    NSMutableData* fctl = [NSMutableData data];
    AppendU32(fctl, sequence++);
    AppendU32(fctl, (uint32_t)pixelWidth);
    AppendU32(fctl, (uint32_t)pixelHeight);
    AppendU32(fctl, 0);
    AppendU32(fctl, 0);
    uint32_t delayMs = (uint32_t)llround(frames[i].duration * 1000);
    AppendU16(fctl, delayMs == 0 ? 1 : (uint16_t)delayMs);
    AppendU16(fctl, 1000);
    [fctl appendBytes:(const uint8_t[]) {0, 0} length:2];
    AppendPNGChunk(out, "fcTL", fctl.bytes, fctl.length);
    if (i == 0) {
      // The first frame is the animation's default image, so its data is a
      // plain IDAT chunk, which carries no sequence number.
      AppendPNGChunk(out, "IDAT", idat.bytes, idat.length);
    } else {
      // Every later frame's data is an fdAT chunk: its sequence number,
      // then the frame's own compressed image.
      NSMutableData* fdat = [NSMutableData data];
      AppendU32(fdat, sequence++);
      [fdat appendBytes:idat.bytes length:idat.length];
      AppendPNGChunk(out, "fdAT", fdat.bytes, fdat.length);
    }
  }
  CGContextRelease(context);
  const uint8_t iend[4] = {0, 0, 0, 0};
  AppendPNGChunk(out, "IEND", iend, 0);
  if (size != NULL) {
    *size = CGSizeMake(pixelWidth, pixelHeight);
  }
  return out;
}

/// Draws one label, truncated to [bounds]'s width and centred in it
/// horizontally and vertically, into [context], whose coordinate system is
/// already scaled to [context]'s pixel size. The label is rendered into a
/// bitmap of its own first: drawing several lines into one context in a row
/// misplaces the later ones, so each label gets a context to itself.
static void DrawSchemeLabel(CGContextRef context, NSString* _Nonnull text,
                            CGRect bounds, CGFloat scale) {
  size_t pixelWidth = (size_t)ceil(bounds.size.width * scale);
  size_t pixelHeight = (size_t)ceil(bounds.size.height * scale);
  if (pixelWidth == 0 || pixelHeight == 0) return;
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef label = CGBitmapContextCreate(
      NULL, pixelWidth, pixelHeight, 8, pixelWidth * 4, space,
      kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
  CGColorSpaceRelease(space);
  if (label == NULL) return;
  CGContextScaleCTM(label, scale, scale);
  CTFontRef font = CTFontCreateWithName(CFSTR("Helvetica"), 11, NULL);
  if (font == NULL) {
    CGContextRelease(label);
    return;
  }
  CGFloat ascent = CTFontGetAscent(font);
  CGFloat descent = CTFontGetDescent(font);
  CGColorRef color = CGColorCreateGenericGray(0.3, 1);
  NSDictionary* attributes = @{
    (__bridge NSString*)kCTFontAttributeName: (__bridge id)font,
    (__bridge NSString*)kCTForegroundColorAttributeName: (__bridge id)color,
  };
  CFAttributedStringRef attributed = CFAttributedStringCreate(
      NULL, (__bridge CFStringRef)text, (__bridge CFDictionaryRef)attributes);
  CGColorRelease(color);
  CFRelease(font);
  if (attributed == NULL) {
    CGContextRelease(label);
    return;
  }
  CTLineRef line = CTLineCreateWithAttributedString(attributed);
  CFRelease(attributed);
  if (line == NULL) {
    CGContextRelease(label);
    return;
  }
  CTLineRef draw = line;
  if (CTLineGetTypographicBounds(line, NULL, NULL, NULL) > bounds.size.width) {
    CTLineRef truncated = CTLineCreateTruncatedLine(
        line, bounds.size.width, kCTLineTruncationEnd, NULL);
    if (truncated != NULL) draw = truncated;
  }
  CGFloat width = CTLineGetTypographicBounds(draw, NULL, NULL, NULL);
  CGFloat x = MAX(0, (bounds.size.width - width) / 2);
  CGFloat baseline =
      (bounds.size.height - (ascent + descent)) / 2 + descent;
  CGContextSaveGState(label);
  CGContextTranslateCTM(label, x, baseline);
  CTLineDraw(draw, label);
  CGContextRestoreGState(label);
  if (draw != line) CFRelease(draw);
  CFRelease(line);
  CGImageRef glyph = CGBitmapContextCreateImage(label);
  CGContextRelease(label);
  if (glyph == NULL) return;
  CGContextDrawImage(context, bounds, glyph);
  CGImageRelease(glyph);
}

@implementation PreviewProvider

- (void)providePreviewForFileRequest:(QLFilePreviewRequest*)request
                   completionHandler:
                       (void (^)(QLPreviewReply* _Nullable reply,
                                 NSError* _Nullable error))handler {
  NSData* data = [NSData dataWithContentsOfURL:request.fileURL];
  if (data == nil) {
    handler(nil, [self corruptFileError]);
    return;
  }

  // Cursor files are sniffed by their content: the extension also previews
  // extensionless files, which resolve to no type of their own.
  size_t count = 0;
  AmpedCursorFrame* frames = AmpedCreateCursorFrames(data, &count);
  if (frames != NULL) {
    [self providePreviewForFrames:frames count:count handler:handler];
    return;
  }

  NSArray<NSArray<NSString*>*>* entries = AmpedParseCursorScheme(data);
  if (entries != nil) {
    [self providePreviewForSchemeEntries:entries data:data
                                 fileURL:request.fileURL
                                 handler:handler];
    return;
  }

  handler(nil, [self corruptFileError]);
}

- (void)providePreviewForFrames:(AmpedCursorFrame* _Nonnull)frames
                          count:(size_t)count
                        handler:
                            (void (^)(QLPreviewReply* _Nullable reply,
                                      NSError* _Nullable error))handler {
  if (count == 1) {
    // A still cursor: its content, cropped from the canvas's empty margins
    // and grown pixel for pixel, so Quick Look never smooths it.
    CGImageRef source = frames[0].image;
    CGImageRef _Nullable content =
        source == NULL ? NULL : AmpedCreateCursorContentImage(source);
    CGImageRelease(frames[0].image);
    free(frames);
    if (content == NULL) {
      handler(nil, [self corruptFileError]);
      return;
    }
    size_t contentWidth = CGImageGetWidth(content);
    size_t contentHeight = CGImageGetHeight(content);
    CGFloat scale = MAX(1,
                        floor(kStillPixelSide / MAX(contentWidth, contentHeight)));
    size_t pixelWidth = (size_t)round(contentWidth * scale);
    size_t pixelHeight = (size_t)round(contentHeight * scale);
    NSData* png = CreateScaledPNG(content, pixelWidth, pixelHeight);
    CGImageRelease(content);
    if (png == nil) {
      handler(nil, [self corruptFileError]);
      return;
    }
    // The reply sizes its content in points; halving the pixel size keeps a
    // Retina screen at one image pixel per screen pixel.
    QLPreviewReply* reply = [[QLPreviewReply alloc]
        initWithDataOfContentType:UTTypePNG
                      contentSize:CGSizeMake(pixelWidth / 2.0,
                                             pixelHeight / 2.0)
               dataCreationBlock:^NSData* _Nullable(QLPreviewReply* unused,
                                                    NSError** error) {
                 return png;
               }];
    handler(reply, nil);
    return;
  }

  // An animated cursor: one looping APNG that plays the frames. Quick Look
  // animates an APNG it reads from a file but renders APNG handed over as
  // reply data as a still, so the animation is written to a file and the
  // reply points at it; the file's own alpha keeps the preview on the
  // window's background, like the still previews do.
  NSData* apng = CreateAnimatedAPNG(frames, count, NULL);
  ReleaseFrames(frames, count);
  if (apng == nil) {
    handler(nil, [self corruptFileError]);
    return;
  }
  // A name derived from the content: previews of the same cursor reuse the
  // one file instead of piling up copies, and a changed cursor never shows
  // the previous animation from a stale cache.
  uint32_t crc = PNGCRC32Update(0, apng.bytes, apng.length);
  NSString* fileName =
      [NSString stringWithFormat:@"amped-cursor-%08x.png", crc];
  NSURL* fileURL = [NSURL
      fileURLWithPath:[NSTemporaryDirectory()
                           stringByAppendingPathComponent:fileName]];
  NSError* writeError = nil;
  if (![apng writeToURL:fileURL
                options:NSDataWritingAtomic
                  error:&writeError]) {
    handler(nil, writeError == nil ? [self corruptFileError] : writeError);
    return;
  }
  QLPreviewReply* reply = [[QLPreviewReply alloc] initWithFileURL:fileURL];
  handler(reply, nil);
}

/// Previews a cursor-scheme file as a grid of the cursor files it names,
/// each labelled with its role. When none of those files can be read — they
/// are missing or corrupt — the preview falls back to the scheme's own text.
- (void)providePreviewForSchemeEntries:
            (NSArray<NSArray<NSString*>*>* _Nonnull)entries
                                  data:(NSData* _Nonnull)data
                               fileURL:(NSURL* _Nonnull)fileURL
                               handler:
                                   (void (^)(QLPreviewReply* _Nullable reply,
                                             NSError* _Nullable error))handler {
  NSURL* folder = [fileURL URLByDeletingLastPathComponent];
  CGImageRef* images = calloc(entries.count, sizeof(CGImageRef));
  if (images == NULL) {
    handler(nil, [self corruptFileError]);
    return;
  }
  NSMutableArray<NSString*>* roles = [NSMutableArray array];
  size_t imageCount = 0;
  for (NSArray<NSString*>* entry in entries) {
    NSURL* cursorURL = [folder URLByAppendingPathComponent:entry[1]];
    NSData* cursorData = [NSData dataWithContentsOfURL:cursorURL];
    CGImageRef image =
        cursorData == nil ? NULL : AmpedCreateCursorImage(cursorData);
    if (image == NULL) continue;
    images[imageCount++] = image;
    [roles addObject:entry[0]];
  }

  if (imageCount == 0) {
    // No cursor file of the scheme could be read: show its text instead.
    free(images);
    QLPreviewReply* reply = [[QLPreviewReply alloc]
        initWithDataOfContentType:UTTypePlainText
                      contentSize:NSZeroSize
               dataCreationBlock:^NSData* _Nullable(QLPreviewReply* unused,
                                                    NSError** error) {
                 return data;
               }];
    handler(reply, nil);
    return;
  }

  // A grid of the readable cursors, drawn into a bitmap of its own.
  size_t maxSide = 0;
  for (size_t i = 0; i < imageCount; i++) {
    maxSide = MAX(maxSide, MAX(CGImageGetWidth(images[i]),
                               CGImageGetHeight(images[i])));
  }
  CGFloat fit = kSchemeCellSide / maxSide;
  CGFloat scale = fit >= 1 ? floor(fit) : fit;
  CGFloat cellSide = MAX(1, round(maxSide * scale));
  const CGFloat padding = 8;
  const CGFloat labelHeight = 16;
  NSUInteger columns = MIN(imageCount, kSchemeMaxColumns);
  NSUInteger rows = (imageCount + columns - 1) / columns;
  CGFloat rowHeight = cellSide + labelHeight + padding;
  CGSize size = CGSizeMake(padding + columns * (cellSide + padding),
                           padding + rows * rowHeight);

  // The grid is drawn at twice the point size, so a Retina screen shows it
  // one image pixel per screen pixel.
  const CGFloat gridScale = 2;
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      NULL, size.width * gridScale, size.height * gridScale, 8,
      (size_t)(size.width * gridScale) * 4, space,
      kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
  CGColorSpaceRelease(space);
  if (context == NULL) {
    for (size_t i = 0; i < imageCount; i++) CGImageRelease(images[i]);
    free(images);
    handler(nil, [self corruptFileError]);
    return;
  }
  CGContextScaleCTM(context, gridScale, gridScale);
  CGContextSetInterpolationQuality(
      context, scale >= 1 ? kCGInterpolationNone : kCGInterpolationHigh);
  for (NSUInteger i = 0; i < imageCount; i++) {
    CGImageRef image = images[i];
    NSUInteger column = i % columns;
    NSUInteger row = i / columns;
    CGFloat imageWidth = CGImageGetWidth(image) * scale;
    CGFloat imageHeight = CGImageGetHeight(image) * scale;
    // The context grows upwards; lay the grid out downwards.
    CGFloat rowTop = padding + row * rowHeight;
    CGFloat x = padding + column * (cellSide + padding) +
        (cellSide - imageWidth) / 2;
    CGFloat y = size.height - rowTop - (cellSide + imageHeight) / 2;
    CGContextDrawImage(
        context, CGRectMake(x, y, imageWidth, imageHeight), image);
    CGRect label = CGRectMake(padding + column * (cellSide + padding),
                              size.height - rowTop - cellSide - labelHeight,
                              cellSide, labelHeight);
    DrawSchemeLabel(context, roles[i], label, gridScale);
  }
  CGImageRef grid = CGBitmapContextCreateImage(context);
  CGContextRelease(context);
  NSData* png = grid == NULL ? nil : CreatePNG(grid);
  if (grid != NULL) CGImageRelease(grid);
  for (size_t i = 0; i < imageCount; i++) CGImageRelease(images[i]);
  free(images);
  if (png == nil) {
    handler(nil, [self corruptFileError]);
    return;
  }
  QLPreviewReply* reply = [[QLPreviewReply alloc]
      initWithDataOfContentType:UTTypePNG
                    contentSize:size
             dataCreationBlock:^NSData* _Nullable(QLPreviewReply* unused,
                                                  NSError** error) {
               return png;
             }];
  handler(reply, nil);
}

- (NSError* _Nonnull)corruptFileError {
  return [NSError errorWithDomain:NSCocoaErrorDomain
                             code:NSFileReadCorruptFileError
                         userInfo:nil];
}

@end