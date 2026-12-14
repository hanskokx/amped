#import <QuickLookUI/QuickLookUI.h>

/// The Quick Look preview of a mouse cursor: the biggest image of a `.cur`,
/// `.ani` (its first frame) or Xcursor file, enlarged to be seen.
@interface PreviewProvider : QLPreviewProvider <QLPreviewingController>
@end
