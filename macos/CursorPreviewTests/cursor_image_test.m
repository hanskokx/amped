// Run with tool/dev/test_cursor_preview.sh.
#import <Foundation/Foundation.h>

#import "AmpedCursorImage.h"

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

static NSData* Cur(void) {
  // A 1x1 32-bit DIB cursor: header, XOR pixel, AND mask row.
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
  Put32(d, 0xff00ff00);
  Put32(d, 0);
  return d;
}

static NSData* Ani(NSData* cur) {
  NSMutableData* list = [NSMutableData dataWithBytes:"fram" length:4];
  [list appendBytes:"icon" length:4];
  Put32(list, (uint32_t)cur.length);
  [list appendData:cur];
  NSMutableData* body = [NSMutableData dataWithBytes:"ACON" length:4];
  [body appendBytes:"LIST" length:4];
  Put32(body, (uint32_t)list.length);
  [body appendData:list];
  NSMutableData* d = [NSMutableData dataWithBytes:"RIFF" length:4];
  Put32(d, (uint32_t)body.length);
  [d appendData:body];
  return d;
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
  }
  if (failures == 0) printf("all cursor tests passed\n");
  return failures == 0 ? 0 : 1;
}
