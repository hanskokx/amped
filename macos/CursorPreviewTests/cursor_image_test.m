// Run with tool/dev/test_cursor_preview.sh.
#import <Foundation/Foundation.h>

#import "AmpedCursorImage.h"
#import "../ThumbnailShared/AmpedThumbnailContext.h"

static int failures = 0;
#define CHECK(cond)                                      \
  do {                                                   \
    if (!(cond)) {                                       \
      fprintf(stderr, "FAIL line %d: %s\n", __LINE__, #cond); \
      failures++;                                        \
    }                                                    \
  } while (0)

static void Put32(NSMutableData* d, uint32_t v) { [d appendBytes:&v length:4]; }

static NSData* Xcursor(void) {
  NSMutableData* d = [NSMutableData dataWithBytes:"Xcur" length:4];
  Put32(d, 16); Put32(d, 0x10000); Put32(d, 2);
  // Two sizes: 1x1 (nominal 8) and 2x2 (nominal 16); the TOC points at them.
  Put32(d, 0xfffd0002); Put32(d, 8); Put32(d, 16 + 24);
  Put32(d, 0xfffd0002); Put32(d, 16); Put32(d, 16 + 24 + 36 + 4);
  for (int i = 0; i < 2; i++) {
    uint32_t side = i == 0 ? 1 : 2;
    Put32(d, 36); Put32(d, 0xfffd0002); Put32(d, side == 1 ? 8 : 16);
    Put32(d, 1); Put32(d, side); Put32(d, side); Put32(d, 0); Put32(d, 0);
    Put32(d, 0);
    for (uint32_t p = 0; p < side * side; p++) Put32(d, 0xffff0000);
  }
  return d;
}

/// An Xcursor file: one image chunk per entry in [images], each
/// `@[nominal, side, argb]` — a [side]x[side] image filled with one color.
static NSData* MakeXcursor(NSArray<NSArray<NSNumber*>*>* images) {
  NSMutableData* d = [NSMutableData dataWithBytes:"Xcur" length:4];
  Put32(d, 16);
  Put32(d, 0x10000);
  Put32(d, (uint32_t)images.count);
  NSUInteger offset = 16 + images.count * 12;
  for (NSArray<NSNumber*>* image in images) {
    uint32_t side = image[1].unsignedIntValue;
    Put32(d, 0xfffd0002);
    Put32(d, image[0].unsignedIntValue);
    Put32(d, (uint32_t)offset);
    offset += 36 + side * side * 4;
  }
  for (NSArray<NSNumber*>* image in images) {
    uint32_t nominal = image[0].unsignedIntValue;
    uint32_t side = image[1].unsignedIntValue;
    Put32(d, 36);
    Put32(d, 0xfffd0002);
    Put32(d, nominal);
    Put32(d, 0);
    Put32(d, side);
    Put32(d, side);
    Put32(d, 0);
    Put32(d, 0);
    Put32(d, 0);
    for (uint32_t p = 0; p < side * side; p++) {
      Put32(d, image[2].unsignedIntValue);
    }
  }
  return d;
}

/// A 1x1 32-bit DIB cursor of one BGRA pixel plus its AND mask row.
static NSData* CurWithPixel(uint32_t bgra) {
  NSMutableData* d = [NSMutableData data];
  uint16_t h[3] = {0, 2, 1};
  [d appendBytes:h length:6];
  uint8_t entry[16] = {1, 1, 0, 0, 0, 0, 0, 0};
  uint32_t size = 40 + 4 + 4, offset = 22;
  memcpy(entry + 8, &size, 4);
  memcpy(entry + 12, &offset, 4);
  [d appendBytes:entry length:16];
  Put32(d, 40); Put32(d, 1); Put32(d, 2);
  uint16_t planes = 1, bpp = 32;
  [d appendBytes:&planes length:2]; [d appendBytes:&bpp length:2];
  Put32(d, 0); Put32(d, 4); Put32(d, 0); Put32(d, 0); Put32(d, 0); Put32(d, 0);
  Put32(d, bgra);
  Put32(d, 0);
  return d;
}

static NSData* Cur(void) { return CurWithPixel(0xff00ff00); }

/// A 2x1 8-bit DIB cursor: a white pixel then a black pixel, with
/// [maskByte] as the first byte of its AND mask row (bit 7 is the left
/// pixel, a set bit means transparent).
static NSData* Cur8(uint8_t maskByte) {
  NSMutableData* d = [NSMutableData data];
  uint16_t h[3] = {0, 2, 1};
  [d appendBytes:h length:6];
  uint8_t entry[16] = {2, 1, 0, 0, 0, 0, 0, 0};
  uint32_t size = 40 + 2 * 4 + 4 + 4, offset = 22;
  memcpy(entry + 8, &size, 4);
  memcpy(entry + 12, &offset, 4);
  [d appendBytes:entry length:16];
  Put32(d, 40);            // biSize
  Put32(d, 2);             // width
  Put32(d, 2);             // height: the XOR row and the mask row
  uint16_t planes = 1, bpp = 8;
  [d appendBytes:&planes length:2]; [d appendBytes:&bpp length:2];
  Put32(d, 0); Put32(d, 0); Put32(d, 0); Put32(d, 0);
  Put32(d, 2);             // biClrUsed
  Put32(d, 0);             // biClrImportant
  Put32(d, 0x00ffffff);    // palette 0: white
  Put32(d, 0x00000000);    // palette 1: black
  uint8_t xorRow[4] = {0, 1, 0, 0};
  [d appendBytes:xorRow length:4];
  uint8_t maskRow[4] = {maskByte, 0, 0, 0};
  [d appendBytes:maskRow length:4];
  return d;
}

/// A 36-byte `anih` header whose display rate at byte 28 is [dispRate],
/// in 1/60ths of a second.
static NSData* Anih(uint32_t dispRate) {
  NSMutableData* d = [NSMutableData data];
  Put32(d, 36); Put32(d, 32); Put32(d, 32); Put32(d, 2); Put32(d, 10);
  Put32(d, 0); Put32(d, 0); Put32(d, dispRate); Put32(d, 0);
  return d;
}

/// A RIFF `ACON` file: the [anih] header, a `LIST fram` of the cursors as
/// `icon` chunks, and the optional `seq ` and `rate` chunks.
static NSData* MakeAni(NSArray<NSData*>* curs, NSData* _Nullable anih,
                       NSArray<NSNumber*>* _Nullable seq,
                       NSArray<NSNumber*>* _Nullable rates) {
  NSMutableData* list = [NSMutableData dataWithBytes:"fram" length:4];
  for (NSData* cur in curs) {
    [list appendBytes:"icon" length:4];
    Put32(list, (uint32_t)cur.length);
    [list appendData:cur];
    if (cur.length & 1) [list appendBytes:"\0" length:1];
  }
  NSMutableData* body = [NSMutableData data];
  [body appendBytes:"LIST" length:4];
  Put32(body, (uint32_t)list.length);
  [body appendData:list];
  if (anih != nil) {
    [body appendBytes:"anih" length:4];
    Put32(body, (uint32_t)anih.length);
    [body appendData:anih];
  }
  if (seq != nil) {
    [body appendBytes:"seq " length:4];
    Put32(body, (uint32_t)(seq.count * 4));
    for (NSNumber* n in seq) Put32(body, n.unsignedIntValue);
  }
  if (rates != nil) {
    [body appendBytes:"rate" length:4];
    Put32(body, (uint32_t)(rates.count * 4));
    for (NSNumber* n in rates) Put32(body, n.unsignedIntValue);
  }
  NSMutableData* d = [NSMutableData dataWithBytes:"RIFF" length:4];
  Put32(d, (uint32_t)(body.length + 4));
  [d appendBytes:"ACON" length:4];
  [d appendData:body];
  return d;
}

static NSData* Ani(NSData* cur) { return MakeAni(@[cur], NULL, NULL, NULL); }

/// Whether the pixel at (x, y) of [image] is the given RGBA color.
static bool PixelIs(CGImageRef image, int x, int y,
                    uint8_t r, uint8_t g, uint8_t b, uint8_t a) {
  size_t width = CGImageGetWidth(image);
  size_t height = CGImageGetHeight(image);
  if (x >= width || y >= height) return false;
  uint32_t* buf = calloc(width * height, 4);
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      buf, width, height, 8, width * 4, space,
      kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
  CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
  uint32_t px = buf[(size_t)y * width + x];
  free(buf);
  CGContextRelease(context);
  CGColorSpaceRelease(space);
  return (px >> 24 & 0xff) == a && (px >> 16 & 0xff) == r &&
      (px >> 8 & 0xff) == g && (px & 0xff) == b;
}

int main(void) {
  @autoreleasepool {
    CGSize size = CGSizeZero;
    NSData* png = AmpedCreateCursorPNG(Xcursor(), &size);
    CHECK(png != nil);
    CHECK(size.width == 2 && size.height == 2);

    size = CGSizeZero;
    CHECK(AmpedCreateCursorPNG(Cur(), &size) != nil);
    CHECK(size.width == 1);

    size = CGSizeZero;
    CHECK(AmpedCreateCursorPNG(Ani(Cur()), &size) != nil);
    CHECK(size.width == 1);

    CHECK(AmpedCreateCursorPNG([NSData data], NULL) == nil);
    CHECK(AmpedCreateCursorPNG([NSData dataWithBytes:"Xcur" length:4], NULL) == nil);
    CHECK(AmpedCreateCursorPNG([NSData dataWithBytes:"RIFF\0\0\0\0ACON" length:12], NULL) == nil);
    // A truncated Xcursor must not read past its end.
    NSData* x = Xcursor();
    CHECK(AmpedCreateCursorPNG([x subdataWithRange:NSMakeRange(0, x.length - 8)], NULL) == nil);

    // Still files yield exactly one frame of no duration.
    for (NSData* data in @[Xcursor(), Cur()]) {
      size_t count = 99;
      AmpedCursorFrame* frames = AmpedCreateCursorFrames(data, &count);
      CHECK(frames != NULL);
      CHECK(count == 1);
      CHECK(frames != NULL && frames[0].duration == 0);
      if (frames != NULL) {
        CGImageRelease(frames[0].image);
        free(frames);
      }
    }

    size_t count = 0;
    AmpedCursorFrame* frames = NULL;

    // An Xcursor file that repeats a size animates: the largest repeated
    // size plays its images in file order, a tenth of a second each.
    NSData* repeated = MakeXcursor(@[
      @[@16, @2, @0xffff0000],
      @[@16, @2, @0xff0000ff],
      @[@8, @1, @0xff00ff00],
    ]);
    frames = AmpedCreateCursorFrames(repeated, &count);
    CHECK(frames != NULL && count == 2);
    if (frames != NULL) {
      CHECK(frames[0].duration == 0.1 && frames[1].duration == 0.1);
      CHECK(PixelIs(frames[0].image, 0, 0, 0xff, 0, 0, 0xff));
      CHECK(PixelIs(frames[1].image, 0, 0, 0, 0, 0xff, 0xff));
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // A chunk's own delay (milliseconds) sets how long its image shows.
    NSMutableData* delayed = [repeated mutableCopy];
    // Both 16-nominal chunks: the second TOC entry's offset locates the
    // second chunk, whose delay word sits 32 bytes in.
    uint32_t secondAt = 16 + 3 * 12 + 36 + 4 * 4;
    uint32_t delay = 250;
    [delayed replaceBytesInRange:NSMakeRange(secondAt + 32, 4) withBytes:&delay];
    frames = AmpedCreateCursorFrames(delayed, &count);
    CHECK(frames != NULL && count == 2);
    if (frames != NULL) {
      CHECK(frames[0].duration == 0.1 && frames[1].duration == 0.25);
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // A repeated smaller size beats a single bigger one: animation wins.
    NSData* smallerRepeated = MakeXcursor(@[
      @[@32, @4, @0xffff0000],
      @[@16, @2, @0xff0000ff],
      @[@16, @2, @0xff00ff00],
    ]);
    frames = AmpedCreateCursorFrames(smallerRepeated, &count);
    CHECK(frames != NULL && count == 2);
    if (frames != NULL) {
      CHECK(frames[0].image != NULL &&
            CGImageGetWidth(frames[0].image) == 2);
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // An animation without a seq chunk plays its frames in file order at the
    // 16ms default duration.
    NSData* blue = CurWithPixel(0xff0000ff);
    NSData* red = CurWithPixel(0xffff0000);
    frames =
        AmpedCreateCursorFrames(MakeAni(@[blue, red], NULL, NULL, NULL), &count);
    CHECK(frames != NULL && count == 2);
    if (frames != NULL) {
      CHECK(frames[0].duration == 0.016 && frames[1].duration == 0.016);
      CHECK(PixelIs(frames[0].image, 0, 0, 0, 0, 0xff, 0xff));
      CHECK(PixelIs(frames[1].image, 0, 0, 0xff, 0, 0, 0xff));
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // The anih display rate replaces the default duration.
    frames = AmpedCreateCursorFrames(MakeAni(@[blue, red], Anih(120), NULL, NULL),
                                     &count);
    CHECK(frames != NULL && count == 2);
    if (frames != NULL) {
      CHECK(frames[0].duration == 2.0 && frames[1].duration == 2.0);
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // A seq chunk plays its frames in its own order, each for its rate's
    // duration; a frame may play more than once.
    frames = AmpedCreateCursorFrames(
        MakeAni(@[blue, red], NULL, @[@1, @0, @1], @[@60, @30, @120]), &count);
    CHECK(frames != NULL && count == 3);
    if (frames != NULL) {
      CHECK(frames[0].duration == 1.0 && frames[1].duration == 0.5 &&
            frames[2].duration == 2.0);
      CHECK(PixelIs(frames[0].image, 0, 0, 0xff, 0, 0, 0xff));
      CHECK(PixelIs(frames[1].image, 0, 0, 0, 0, 0xff, 0xff));
      CHECK(PixelIs(frames[2].image, 0, 0, 0xff, 0, 0, 0xff));
      for (size_t i = 0; i < count; i++) CGImageRelease(frames[i].image);
      free(frames);
    }

    // A cursor-scheme file: BOM, CRLF lines, sections and Path keys, with a
    // repeated role taking its last Path.
    NSArray<NSArray<NSString*>*>* entries = AmpedParseCursorScheme(
        [@"\u{FEFF}[Arrow]\r\nPath=a.cur\r\nWidth=32\r\n\r\n[Wait]\r\nPath=b.ani\r\n"
            dataUsingEncoding:NSUTF8StringEncoding]);
    CHECK(entries != nil);
    CHECK(entries != nil && entries.count == 2);
    CHECK((entries != nil &&
           [entries[0] isEqual:@[ @"Arrow", @"a.cur" ]]));
    CHECK((entries != nil && [entries[1] isEqual:@[ @"Wait", @"b.ani" ]]));
    entries = AmpedParseCursorScheme(
        [@"[Arrow]\r\nPath=a.cur\r\n[Wait]\r\nPath=b.ani\r\n[Arrow]\r\nPath=c.cur\r\n"
            dataUsingEncoding:NSUTF8StringEncoding]);
    CHECK(entries != nil && entries.count == 2);
    CHECK((entries != nil && [entries[0] isEqual:@[ @"Arrow", @"c.cur" ]]));
    // Not a scheme: binary data, or text without a Path under a section.
    CHECK(AmpedParseCursorScheme(Cur()) == nil);
    CHECK(AmpedParseCursorScheme(
              [@"hello\nworld" dataUsingEncoding:NSUTF8StringEncoding]) == nil);
    CHECK(AmpedParseCursorScheme(
              [@"[Arrow]\nWidth=32" dataUsingEncoding:NSUTF8StringEncoding]) ==
          nil);

    // The AND mask always wins, even over a palette color.
    CGImageRef image = AmpedCreateCursorImage(Cur8(0x80));
    CHECK(image != NULL);
    if (image != NULL) {
      CHECK(PixelIs(image, 0, 0, 0, 0, 0, 0));
      CHECK(PixelIs(image, 1, 0, 0, 0, 0, 0xff));
      CGImageRelease(image);
    }
    // A solid mask on a palette cursor is an invert-video cursor: only its
    // index-0 pixel is transparent, the rest is opaque.
    image = AmpedCreateCursorImage(Cur8(0xff));
    CHECK(image != NULL);
    if (image != NULL) {
      CHECK(PixelIs(image, 0, 0, 0, 0, 0, 0));
      CHECK(PixelIs(image, 1, 0, 0, 0, 0, 0xff));
      CGImageRelease(image);
    }
    // A 32-bit pixel with no alpha relies on its color instead.
    image = AmpedCreateCursorImage(CurWithPixel(0x00ff0000));
    CHECK(image != NULL);
    if (image != NULL) {
      CHECK(PixelIs(image, 0, 0, 0xff, 0, 0, 0xff));
      CGImageRelease(image);
    }

    // The content crop cuts a canvas down to its opaque pixels.
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    uint32_t canvasBuf[16] = {0};
    canvasBuf[1 * 4 + 1] = canvasBuf[1 * 4 + 2] = 0xffff0000;
    canvasBuf[2 * 4 + 1] = canvasBuf[2 * 4 + 2] = 0xffff0000;
    CGContextRef context = CGBitmapContextCreate(
        canvasBuf, 4, 4, 8, 4 * 4, space,
        kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef canvas = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    CHECK(canvas != NULL);
    CGImageRef content = AmpedCreateCursorContentImage(canvas);
    CHECK(content != NULL);
    if (content != NULL) {
      CHECK(CGImageGetWidth(content) == 2 && CGImageGetHeight(content) == 2);
      CHECK(PixelIs(content, 0, 0, 0xff, 0, 0, 0xff));
      CGImageRelease(content);
    }
    CGImageRelease(canvas);
    // A canvas with no empty margins comes back as itself.
    memset(canvasBuf, 0xff, sizeof(canvasBuf));
    context = CGBitmapContextCreate(
        canvasBuf, 4, 4, 8, 4 * 4, space,
        kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef full = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    CGColorSpaceRelease(space);
    CHECK(full != NULL);
    content = AmpedCreateCursorContentImage(full);
    CHECK(content == full);
    if (content != NULL) CGImageRelease(content);
    CGImageRelease(full);
  }
  // A thumbnail's drawing block gets size x scale pixels and no transform:
  // once scaled, a fill of the size in points reaches every pixel.
  {
    uint32_t pixels[4 * 6] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(
        pixels, 4, 6, 8, 4 * 4, space,
        kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(space);
    AmpedScaleContextToPoints(context, CGSizeMake(2, 3));
    CGContextSetRGBFillColor(context, 1, 0, 0, 1);
    CGContextFillRect(context, CGRectMake(0, 0, 2, 3));
    int filled = 0;
    for (int i = 0; i < 4 * 6; i++) filled += pixels[i] != 0;
    CHECK(filled == 4 * 6);
    CGContextRelease(context);
  }
  if (failures == 0) printf("all cursor tests passed\n");
  return failures == 0 ? 0 : 1;
}