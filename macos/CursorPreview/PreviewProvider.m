#import "PreviewProvider.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import "AmpedCursorImage.h"

/// Cursors are small, so the preview is drawn at least this many points wide.
static const CGFloat kMinimumSide = 128;

@implementation PreviewProvider

- (void)providePreviewForFileRequest:(QLFilePreviewRequest*)request
                   completionHandler:
                       (void (^)(QLPreviewReply* _Nullable reply,
                                 NSError* _Nullable error))handler {
  NSData* data = [NSData dataWithContentsOfURL:request.fileURL];
  CGSize size = CGSizeZero;
  NSData* png = data == nil ? nil : AmpedCreateCursorPNG(data, &size);
  if (png == nil) {
    handler(nil, [NSError errorWithDomain:NSCocoaErrorDomain
                                     code:NSFileReadCorruptFileError
                                 userInfo:nil]);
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
}

@end
