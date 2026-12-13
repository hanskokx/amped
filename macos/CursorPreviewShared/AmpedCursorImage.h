#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

/// Reads the biggest image of a cursor file: a Windows `.cur`, an animated
/// `.ani` (its first frame) or an Xcursor file. Returns a retained image the
/// caller releases, or NULL when the data is not a cursor.
CGImageRef _Nullable AmpedCreateCursorImage(NSData* _Nonnull data);

/// The same as PNG data, with the image's size in [size].
NSData* _Nullable AmpedCreateCursorPNG(NSData* _Nonnull data,
                                       CGSize* _Nullable size);
