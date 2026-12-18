#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

/// Reads the biggest image of a cursor file: a Windows `.cur`, an animated
/// `.ani` (its first frame) or an Xcursor file. Returns a retained image the
/// caller releases, or NULL when the data is not a cursor.
CGImageRef _Nullable AmpedCreateCursorImage(NSData* _Nonnull data);

/// The content of a cursor image: its opaque pixels, cropped away from the
/// transparent margins a cursor canvas often carries. Returns a retained
/// image the caller releases — a crop of [image], or [image] itself when it
/// has no margins to crop — or NULL when it has no pixels to read.
CGImageRef _Nullable AmpedCreateCursorContentImage(CGImageRef _Nonnull image);

/// The same as PNG data, with the image's size in [size].
NSData* _Nullable AmpedCreateCursorPNG(NSData* _Nonnull data,
                                       CGSize* _Nullable size);

/// One frame of a cursor: the image and the seconds it is shown. The duration
/// is 0 for the single frame of a static cursor file.
typedef struct {
  CGImageRef _Nullable image;
  NSTimeInterval duration;
} AmpedCursorFrame;

/// Decodes every frame of a cursor file in play order: an animated `.ani`
/// yields one frame per animation step, an Xcursor file that repeats an
/// image size yields those images in file order, while `.cur` and `.ico`
/// files yield a single frame. Returns a malloc'd array of [count] frames,
/// or NULL when the data is not a cursor. The caller releases every frame's
/// image and frees the array.
AmpedCursorFrame* _Nullable AmpedCreateCursorFrames(NSData* _Nonnull data,
                                                    size_t* _Nullable count);

/// The entries of a cursor-scheme file: a UTF-8 INI text file whose sections
/// name cursor roles (`[Arrow]`) and whose `Path` keys give the cursor file
/// each role uses. Returns one `@[role, path]` pair per section, in file
/// order, or nil when the data is not a scheme. The paths are relative to
/// the scheme's own folder, which this function does not read.
NSArray<NSArray<NSString*>*>* _Nullable AmpedParseCursorScheme(
    NSData* _Nonnull data);