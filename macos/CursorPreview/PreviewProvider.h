#import <QuickLookUI/QuickLookUI.h>

/// The Quick Look preview of a mouse cursor: a `.cur` or Xcursor file as its
/// biggest image, an animated `.ani` as a looping animation, and a `.crs`
/// cursor scheme as a grid of the cursors it names, enlarged to be seen.
@interface PreviewProvider : QLPreviewProvider <QLPreviewingController>
@end
