#import "ThumbnailProvider.h"

#import "AmpedCursorImage.h"

@implementation ThumbnailProvider

- (void)provideThumbnailForFileRequest:(QLFileThumbnailRequest*)request
                     completionHandler:
                         (void (^)(QLThumbnailReply* _Nullable reply,
                                   NSError* _Nullable error))handler {
  NSData* data = [NSData dataWithContentsOfURL:request.fileURL
                                       options:NSDataReadingMappedIfSafe
                                         error:nil];
  CGImageRef image = data == nil ? NULL : AmpedCreateCursorImage(data);
  if (image == NULL && data != nil) {
    // A cursor-scheme file: the first cursor file it names that can be read.
    NSArray<NSArray<NSString*>*>* entries = AmpedParseCursorScheme(data);
    NSURL* folder = [request.fileURL URLByDeletingLastPathComponent];
    for (NSArray<NSString*>* entry in entries) {
      NSURL* cursorURL = [folder URLByAppendingPathComponent:entry[1]];
      NSData* cursorData = [NSData dataWithContentsOfURL:cursorURL
                                                 options:NSDataReadingMappedIfSafe
                                                   error:nil];
      image = cursorData == nil ? NULL : AmpedCreateCursorImage(cursorData);
      if (image != NULL) break;
    }
  }
  if (image == NULL) {
    handler(nil, [NSError errorWithDomain:NSCocoaErrorDomain
                                     code:NSFileReadCorruptFileError
                                 userInfo:nil]);
    return;
  }
  CGFloat width = CGImageGetWidth(image);
  CGFloat height = CGImageGetHeight(image);
  // The drawing context is in pixels, the reply's size in points.
  CGFloat density = request.scale;
  CGSize available = CGSizeMake(request.maximumSize.width * density,
                                request.maximumSize.height * density);
  // Whole-number steps up, so a 32 pixel cursor is not smeared; down to fit
  // when the icon is smaller than the cursor.
  CGFloat fit = MIN(available.width / width, available.height / height);
  CGFloat scale = fit >= 1 ? floor(fit) : fit;
  CGSize pixels = CGSizeMake(MAX(1, round(width * scale)),
                             MAX(1, round(height * scale)));
  CGSize size = CGSizeMake(pixels.width / density, pixels.height / density);
  QLThumbnailReply* reply = [QLThumbnailReply
      replyWithContextSize:size
                drawingBlock:^BOOL(CGContextRef context) {
                  CGContextSetInterpolationQuality(
                      context, scale >= 1 ? kCGInterpolationNone
                                          : kCGInterpolationHigh);
                  CGContextDrawImage(
                      context, CGRectMake(0, 0, pixels.width, pixels.height),
                      image);
                  CGImageRelease(image);
                  return YES;
                }];
  handler(reply, nil);
}

@end