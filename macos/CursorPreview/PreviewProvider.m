#import "PreviewProvider.h"

#import <CoreText/CoreText.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import "AmpedCursorImage.h"

/// Cursors are small, so the preview is drawn at least this many points wide.
static const CGFloat kMinimumSide = 128;
/// The longest side of one cell of a cursor-scheme preview grid.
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

/// Encodes the frames as one looping GIF, each frame upscaled to be seen and
/// shown for its own duration. Frames smaller than the biggest one are drawn
/// at the top left of the animation's canvas. Returns nil when encoding
/// fails; [size] receives the GIF's pixel size.
static NSData* _Nullable CreateAnimatedGIF(AmpedCursorFrame* _Nonnull frames,
                                           size_t count,
                                           CGSize* _Nullable size) {
  size_t width = 0;
  size_t height = 0;
  for (size_t i = 0; i < count; i++) {
    width = MAX(width, CGImageGetWidth(frames[i].image));
    height = MAX(height, CGImageGetHeight(frames[i].image));
  }
  if (width == 0 || height == 0) return nil;
  CGFloat scale = MAX(1, floor(kMinimumSide / MAX(width, height)));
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
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)out,
      (__bridge CFStringRef)UTTypeGIF.identifier, count, NULL);
  if (destination == NULL) {
    CGContextRelease(context);
    return nil;
  }
  NSDictionary* options = @{
    (NSString*)kCGImagePropertyGIFLoopCount: @0,
  };
  CGImageDestinationSetProperties(destination,
                                  (__bridge CFDictionaryRef)options);
  for (size_t i = 0; i < count; i++) {
    CGContextClearRect(context, CGRectMake(0, 0, pixelWidth, pixelHeight));
    CGFloat frameWidth = CGImageGetWidth(frames[i].image) * scale;
    CGFloat frameHeight = CGImageGetHeight(frames[i].image) * scale;
    CGContextDrawImage(context, CGRectMake(0, 0, frameWidth, frameHeight),
                       frames[i].image);
    CGImageRef canvas = CGBitmapContextCreateImage(context);
    if (canvas != NULL) {
      NSDictionary* frameOptions = @{
        (NSString*)kCGImagePropertyGIFDictionary: @{
          (NSString*)kCGImagePropertyGIFDelayTime: @(frames[i].duration),
          (NSString*)kCGImagePropertyGIFUnclampedDelayTime:
              @(frames[i].duration),
        },
      };
      CGImageDestinationAddImage(
          destination, canvas, (__bridge CFDictionaryRef)frameOptions);
      CGImageRelease(canvas);
    }
  }
  CGContextRelease(context);
  BOOL ok = CGImageDestinationFinalize(destination);
  CFRelease(destination);
  if (!ok) return nil;
  if (size != NULL) {
    *size = CGSizeMake(pixelWidth, pixelHeight);
  }
  return out;
}

/// Draws one label, truncated to [bounds]'s width and centred in it
/// horizontally and vertically. The context's origin is at its bottom left.
static void DrawSchemeLabel(CGContextRef context, NSString* _Nonnull text,
                            CGRect bounds) {
  CTFontRef font = CTFontCreateWithName(CFSTR("Helvetica"), 11, NULL);
  if (font == NULL) return;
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
  if (attributed == NULL) return;
  CTLineRef line = CTLineCreateWithAttributedString(attributed);
  CFRelease(attributed);
  if (line == NULL) return;
  CTLineRef draw = line;
  if (CTLineGetTypographicBounds(line, NULL, NULL, NULL) > bounds.size.width) {
    CTLineRef truncated = CTLineCreateTruncatedLine(
        line, bounds.size.width, kCTLineTruncationEnd, NULL);
    if (truncated != NULL) draw = truncated;
  }
  CGFloat width = CTLineGetTypographicBounds(draw, NULL, NULL, NULL);
  CGFloat x = bounds.origin.x + MAX(0, (bounds.size.width - width) / 2);
  CGFloat baseline =
      bounds.origin.y + (bounds.size.height - (ascent + descent)) / 2 +
      descent;
  CGContextSaveGState(context);
  CGContextTranslateCTM(context, x, baseline);
  CTLineDraw(draw, context);
  CGContextRestoreGState(context);
  if (draw != line) CFRelease(draw);
  CFRelease(line);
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
    // A still cursor: a PNG the preview scales up.
    CGSize size =
        CGSizeMake(CGImageGetWidth(frames[0].image),
                   CGImageGetHeight(frames[0].image));
    NSData* png = CreatePNG(frames[0].image);
    CGImageRelease(frames[0].image);
    free(frames);
    if (png == nil) {
      handler(nil, [self corruptFileError]);
      return;
    }
    CGFloat scale = MAX(1, floor(kMinimumSide / MAX(size.width, size.height)));
    QLPreviewReply* reply = [[QLPreviewReply alloc]
        initWithDataOfContentType:UTTypePNG
                      contentSize:CGSizeMake(size.width * scale,
                                             size.height * scale)
               dataCreationBlock:^NSData* _Nullable(QLPreviewReply* unused,
                                                    NSError** error) {
                 return png;
               }];
    handler(reply, nil);
    return;
  }

  // An animated cursor: one looping GIF that plays the frames.
  CGSize size = CGSizeZero;
  NSData* gif = CreateAnimatedGIF(frames, count, &size);
  ReleaseFrames(frames, count);
  if (gif == nil) {
    handler(nil, [self corruptFileError]);
    return;
  }
  QLPreviewReply* reply = [[QLPreviewReply alloc]
      initWithDataOfContentType:UTTypeGIF
                    contentSize:size
             dataCreationBlock:^NSData* _Nullable(QLPreviewReply* unused,
                                                  NSError** error) {
               return gif;
             }];
  handler(reply, nil);
}

/// Previews a cursor-scheme file as a grid of the cursor files it names,
/// each labelled with its role. Sandboxed extensions may not be able to read
/// those files, so the preview falls back to the scheme's own text when none
/// of them can be read.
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

  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGContextRef context = CGBitmapContextCreate(
      NULL, size.width, size.height, 8, (size_t)size.width * 4, space,
      kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
  CGColorSpaceRelease(space);
  if (context == NULL) {
    for (size_t i = 0; i < imageCount; i++) CGImageRelease(images[i]);
    free(images);
    handler(nil, [self corruptFileError]);
    return;
  }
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
    DrawSchemeLabel(context, roles[i], label);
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