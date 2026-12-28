#import "AmpedSkinImage.h"

#import <ImageIO/ImageIO.h>
#include <pwd.h>
#include <unistd.h>

BOOL AmpedSkinIconsAreOff(void) {
  struct passwd* user = getpwuid(getuid());
  if (user == NULL) return NO;
  NSString* path = [NSString
      stringWithFormat:@"%s/Library/Application Support/com.ampedplayer.amped/amped/previews/no-icons",
                       user->pw_dir];
  return [NSFileManager.defaultManager fileExistsAtPath:path];
}

NSData* AmpedCreateSkinPNG(NSURL* url, int layout, int scale,
                             CGSize* size) {
  NSData* data = [NSData dataWithContentsOfURL:url
                                       options:NSDataReadingMappedIfSafe
                                         error:nil];
  if (data == nil) return nil;
  // Drawn as the file managers on Windows and Linux draw it, without running
  // any of the skin's scripts. The skin's name is in the song title.
  NSString* title = [[url.lastPathComponent.stringByDeletingPathExtension
      stringByReplacingOccurrencesOfString:@"_"
                                withString:@" "] uppercaseString];
  SkinPreviewImage image, scaled;
  if (skin_preview_render(data.bytes, data.length, title.UTF8String, layout,
                          &image) != 0) {
    return nil;
  }
  int longest = MAX(image.width, image.height);
  int failed = skin_preview_fit(&image, longest * scale, &scaled);
  skin_preview_free(&image);
  if (failed) return nil;
  *size = CGSizeMake(scaled.width, scaled.height);
  uint8_t* png = NULL;
  size_t length = 0;
  failed = skin_preview_encode_png(&scaled, &png, &length);
  skin_preview_free(&scaled);
  if (failed) return nil;
  return [NSData dataWithBytesNoCopy:png length:length freeWhenDone:YES];
}
