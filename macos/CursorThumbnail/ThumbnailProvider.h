#import <QuickLookThumbnailing/QuickLookThumbnailing.h>

/// The Finder icon of a mouse cursor file: its biggest image (the first frame
/// of an animated `.ani`, the first readable cursor of a `.crs` scheme),
/// enlarged in whole steps so the pixels stay sharp.
@interface ThumbnailProvider : QLThumbnailProvider
@end
