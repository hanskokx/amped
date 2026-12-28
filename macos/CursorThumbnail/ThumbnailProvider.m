#import "ThumbnailProvider.h"

#import "../ThumbnailShared/AmpedThumbnailContext.h"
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
  // The icon shows the cursor's content, not the empty margins of its
  // canvas, so the cursor fills the icon.
  CGImageRef content =
      image == NULL ? NULL : AmpedCreateCursorContentImage(image);
  if (image != NULL) CGImageRelease(image);
  if (content == NULL) {
    handler(nil, [NSError errorWithDomain:NSCocoaErrorDomain
                                     code:NSFileReadCorruptFileError
                                 userInfo:nil]);
    return;
  }
  CGFloat width = CGImageGetWidth(content);
  CGFloat height = CGImageGetHeight(content);
  // The reply's context size is in points, and the block scales its context
  // to draw in points too; the context fills the request's maximum size.
  CGSize contextSize = request.maximumSize;
  CGFloat availableWidth = contextSize.width * request.scale;
  CGFloat availableHeight = contextSize.height * request.scale;
  // Whole-number steps up, so a 32 pixel cursor is not smeared; down to fit
  // when the icon is smaller than the cursor.
  CGFloat fit = MIN(availableWidth / width, availableHeight / height);
  CGFloat scale = fit >= 1 ? floor(fit) : fit;
  CGFloat drawnWidth = MAX(1, width * scale) / request.scale;
  CGFloat drawnHeight = MAX(1, height * scale) / request.scale;
  QLThumbnailReply* reply = [QLThumbnailReply
      replyWithContextSize:contextSize
                drawingBlock:^BOOL(CGContextRef context) {
                  AmpedScaleContextToPoints(context, contextSize);
                  CGContextSetInterpolationQuality(
                      context, scale >= 1 ? kCGInterpolationNone
                                          : kCGInterpolationHigh);
                  CGContextDrawImage(context,
                                     CGRectMake(
                                         (contextSize.width - drawnWidth) / 2,
                                         (contextSize.height - drawnHeight) /
                                             2,
                                         drawnWidth, drawnHeight),
                                     content);
                  CGImageRelease(content);
                  return YES;
                }];
  handler(reply, nil);
}

@end