#import "ThumbnailProvider.h"

#import <ImageIO/ImageIO.h>

#import "../ThumbnailShared/AmpedThumbnailContext.h"
#import "AmpedSkinImage.h"

@implementation ThumbnailProvider

- (void)provideThumbnailForFileRequest:(QLFileThumbnailRequest*)request
                     completionHandler:
                         (void (^)(QLThumbnailReply* _Nullable reply,
                                   NSError* _Nullable error))handler {
  if (AmpedSkinIconsAreOff()) {
    // No reply and no error: Finder keeps the file type's own icon.
    handler(nil, nil);
    return;
  }
  CGSize size;
  NSData* png =
      AmpedCreateSkinPNG(request.fileURL, SKIN_PREVIEW_ICON, 1, &size);
  CGImageRef image = NULL;
  if (png != nil) {
    CGImageSourceRef source =
        CGImageSourceCreateWithData((__bridge CFDataRef)png, NULL);
    if (source != NULL) {
      image = CGImageSourceCreateImageAtIndex(source, 0, NULL);
      CFRelease(source);
    }
  }
  if (image == NULL) {
    handler(nil, [NSError errorWithDomain:NSCocoaErrorDomain
                                     code:NSFileReadCorruptFileError
                                 userInfo:nil]);
    return;
  }
  // The reply's context has the picture's shape, as large as the request
  // allows, so Finder frames the skin and not empty margins around it.
  CGFloat width = CGImageGetWidth(image);
  CGFloat height = CGImageGetHeight(image);
  CGFloat fit = MIN(request.maximumSize.width / width,
                    request.maximumSize.height / height);
  CGSize contextSize = CGSizeMake(width * fit, height * fit);
  BOOL enlarged = fit * request.scale >= 2;
  QLThumbnailReply* reply = [QLThumbnailReply
      replyWithContextSize:contextSize
                drawingBlock:^BOOL(CGContextRef context) {
                  AmpedScaleContextToPoints(context, contextSize);
                  // Sharp pixels when enlarged, smooth when shrunk.
                  CGContextSetInterpolationQuality(
                      context, enlarged ? kCGInterpolationNone
                                        : kCGInterpolationHigh);
                  CGContextDrawImage(
                      context,
                      CGRectMake(0, 0, contextSize.width, contextSize.height),
                      image);
                  CGImageRelease(image);
                  return YES;
                }];
  handler(reply, nil);
}

@end
