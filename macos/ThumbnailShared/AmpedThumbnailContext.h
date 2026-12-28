// Shared by the Quick Look thumbnail extensions.

#import <CoreGraphics/CoreGraphics.h>

/// Makes `context`, as `replyWithContextSize:drawingBlock:` hands it over,
/// draw in the points of `size`. It is a bitmap of `size` times the request's
/// scale in pixels with no transform applied, so drawing in points without
/// this fills only the bottom left quarter of a Retina thumbnail.
static inline void AmpedScaleContextToPoints(CGContextRef context,
                                             CGSize size) {
  CGRect bounds = CGContextGetClipBoundingBox(context);
  CGContextScaleCTM(context, bounds.size.width / size.width,
                    bounds.size.height / size.height);
}
