// The macOS tray for amped_tray: an NSStatusItem with an NSMenu built from a
// JSON description.
//
// The menu is described by an array of items, each a dictionary with:
//   separator  true for a separator line
//   label      the title
//   enabled    false greys the item out (default true)
//   checked / mixed   the check mark state
//   id         what the selection callback receives (leaf items)
//   items      a submenu (an item with children opens it)
//   icon       base64 PNG shown beside the title, as it is, 40 points wide
//   symbol     the name of an SF Symbol drawn in front of the title, as part
//              of the title itself (see ATTitleWithSymbol)
//   card       a now-playing view instead of a title (see ATPlayerView)
//
// All of this runs on the main thread, where Dart calls it.

#import <Cocoa/Cocoa.h>

typedef void (*ATSelectedCallback)(int64_t id);

/// The width in points a menu item's picture is shown at.
static const CGFloat kATItemPictureWidth = 40;

@interface ATTray : NSObject
@property(nonatomic, strong) NSStatusItem* statusItem;
@property(nonatomic) ATSelectedCallback callback;
- (void)choose:(id)sender;
@end

@implementation ATTray
- (void)choose:(id)sender {
  // A menu item or a button in a card: both carry the id as their tag.
  if (self.callback != NULL) self.callback((int64_t)[sender tag]);
}
@end

static NSImage* ATPictureOf(NSDictionary* spec) {
  id icon = spec[@"icon"];
  if ([icon isKindOfClass:[NSString class]] && [icon length] > 0) {
    NSData* data = [[NSData alloc] initWithBase64EncodedString:icon options:0];
    NSImage* image = data == nil ? nil : [[NSImage alloc] initWithData:data];
    if (image != nil) {
      NSSize size = image.size;
      CGFloat height =
          size.width > 0 ? kATItemPictureWidth * size.height / size.width : kATItemPictureWidth;
      image.size = NSMakeSize(kATItemPictureWidth, height);
      image.template = NO;
      return image;
    }
  }
  return nil;
}

static NSControlStateValue ATStateOf(NSDictionary* spec) {
  return [spec[@"checked"] boolValue]   ? NSControlStateValueOn
         : [spec[@"mixed"] boolValue] ? NSControlStateValueMixed
                                       : NSControlStateValueOff;
}

static NSString* ATLabelOf(NSDictionary* spec) {
  return [spec[@"label"] isKindOfClass:[NSString class]] ? spec[@"label"] : @"";
}


// ---- The now-playing card ----------------------------------------------------

static const CGFloat kATCardWidth = 300;
static const CGFloat kATCardPadding = 14;

static NSString* ATClock(NSInteger seconds) {
  if (seconds < 0) seconds = 0;
  NSInteger hours = seconds / 3600;
  NSInteger minutes = (seconds % 3600) / 60;
  NSInteger rest = seconds % 60;
  return hours > 0 ? [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)hours, (long)minutes, (long)rest]
                   : [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)rest];
}

static NSImage* ATSymbol(NSString* name, CGFloat pointSize, NSString* description) {
  if (@available(macOS 11.0, *)) {
    NSImage* image = [NSImage imageWithSystemSymbolName:name accessibilityDescription:description];
    NSImageSymbolConfiguration* config =
        [NSImageSymbolConfiguration configurationWithPointSize:pointSize
                                                        weight:NSFontWeightRegular];
    return [image imageWithSymbolConfiguration:config] ?: image;
  }
  return nil;
}

/// The title with an SF Symbol in front of it. The picture is part of the
/// attributed title, so it is drawn wherever the title is; a menu item's own
/// image is not drawn by every system. The symbol takes a fixed width, so the
/// titles line up, and is tinted when it is drawn, so it follows the menu's
/// colors.
static NSAttributedString* ATTitleWithSymbol(NSString* title, NSString* symbolName) {
  NSImage* base;
  if ([symbolName hasPrefix:@"text:"]) {
    // A few characters drawn as the picture, for what no symbol says (2×).
    NSString* glyph = [symbolName substringFromIndex:5];
    NSDictionary* attributes = @{
      NSFontAttributeName : [NSFont systemFontOfSize:11 weight:NSFontWeightBold],
      NSForegroundColorAttributeName : NSColor.blackColor
    };
    NSSize size = [glyph sizeWithAttributes:attributes];
    base = [NSImage imageWithSize:size
                          flipped:NO
                   drawingHandler:^BOOL(NSRect rect) {
                     [glyph drawAtPoint:NSZeroPoint withAttributes:attributes];
                     return YES;
                   }];
  } else {
    base = ATSymbol(symbolName, 13, nil);
  }
  if (base == nil) return nil;
  NSSize canvas = NSMakeSize(18, 14);
  NSImage* tinted = [NSImage imageWithSize:canvas
                                   flipped:NO
                            drawingHandler:^BOOL(NSRect rect) {
                              NSSize size = base.size;
                              NSRect target = NSMakeRect((rect.size.width - size.width) / 2,
                                                         (rect.size.height - size.height) / 2,
                                                         size.width, size.height);
                              [base drawInRect:target];
                              [NSColor.labelColor set];
                              NSRectFillUsingOperation(target, NSCompositingOperationSourceIn);
                              return YES;
                            }];
  NSTextAttachment* attachment = [[NSTextAttachment alloc] init];
  attachment.image = tinted;
  attachment.bounds = NSMakeRect(0, -3, canvas.width, canvas.height);
  NSMutableAttributedString* result =
      [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
  NSString* text = [@"  " stringByAppendingString:title];
  [result appendAttributedString:[[NSAttributedString alloc]
                                     initWithString:text
                                         attributes:@{NSFontAttributeName : [NSFont menuFontOfSize:0]}]];
  return result;
}

/// A thin progress bar drawn in the menu's own colors.
@interface ATProgressBar : NSView
@property(nonatomic) CGFloat fraction;
@property(nonatomic, strong) NSColor* fill;
@end

@implementation ATProgressBar
- (void)setFraction:(CGFloat)fraction {
  fraction = MAX(0, MIN(1, fraction));
  if (fraction == _fraction) return;
  _fraction = fraction;
  [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirty {
  NSRect bounds = self.bounds;
  CGFloat radius = bounds.size.height / 2;
  [[NSColor.labelColor colorWithAlphaComponent:0.2] setFill];
  [[NSBezierPath bezierPathWithRoundedRect:bounds xRadius:radius yRadius:radius] fill];
  if (self.fraction > 0) {
    NSRect filled = bounds;
    filled.size.width = MAX(bounds.size.height, bounds.size.width * self.fraction);
    [(self.fill ?: NSColor.labelColor) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:filled xRadius:radius yRadius:radius] fill];
  }
}
@end

/// The card at the top of the tray menu: the cover, the track, how far along
/// it is, and the transport buttons. Its buttons call the tray with their id
/// as the tag.
@interface ATPlayerView : NSView
@property(nonatomic, strong) NSImageView* artwork;
@property(nonatomic, strong) NSTextField* title;
@property(nonatomic, strong) NSTextField* subtitle;
@property(nonatomic, strong) NSTextField* elapsed;
@property(nonatomic, strong) NSTextField* duration;
@property(nonatomic, strong) ATProgressBar* bar;
@property(nonatomic, strong) NSButton* shuffle;
@property(nonatomic, strong) NSButton* repeat;
@property(nonatomic, strong) NSButton* previous;
@property(nonatomic, strong) NSButton* toggle;
@property(nonatomic, strong) NSButton* next;
@property(nonatomic) BOOL showProgress;
@property(nonatomic) BOOL showArtwork;
@property(nonatomic, strong) NSColor* accent;
- (instancetype)initWithSpec:(NSDictionary*)spec tray:(ATTray*)tray;
- (void)applySpec:(NSDictionary*)spec;
@end

static NSTextField* ATLabel(CGFloat size, NSFontWeight weight, NSColor* color) {
  NSTextField* field = [NSTextField labelWithString:@""];
  field.font = [NSFont systemFontOfSize:size weight:weight];
  field.textColor = color;
  field.lineBreakMode = NSLineBreakByTruncatingTail;
  return field;
}

static NSButton* ATButton(ATTray* tray, NSInteger tag, CGFloat size) {
  NSButton* button = [[NSButton alloc] initWithFrame:NSMakeRect(0, 0, size, size)];
  button.bordered = NO;
  button.imagePosition = NSImageOnly;
  button.target = tray;
  button.action = @selector(choose:);
  button.tag = tag;
  button.contentTintColor = NSColor.labelColor;
  return button;
}

@implementation ATPlayerView
- (instancetype)initWithSpec:(NSDictionary*)spec tray:(ATTray*)tray {
  self = [super initWithFrame:NSZeroRect];
  if (self == nil) return nil;
  _showArtwork = [spec[@"showArtwork"] boolValue];
  _showProgress = [spec[@"showProgress"] boolValue];
  CGFloat blockHeight = _showArtwork ? 64 : 38;
  CGFloat height = kATCardPadding + blockHeight + 12 + (_showProgress ? 26 : 0) + 36 + 8;
  self.frame = NSMakeRect(0, 0, kATCardWidth, height);

  CGFloat top = height - kATCardPadding;
  CGFloat textX = kATCardPadding;
  if (_showArtwork) {
    _artwork = [[NSImageView alloc]
        initWithFrame:NSMakeRect(kATCardPadding, top - 64, 64, 64)];
    _artwork.imageScaling = NSImageScaleProportionallyUpOrDown;
    _artwork.wantsLayer = YES;
    _artwork.layer.cornerRadius = 8;
    _artwork.layer.masksToBounds = YES;
    _artwork.layer.backgroundColor = [[NSColor.labelColor colorWithAlphaComponent:0.1] CGColor];
    [self addSubview:_artwork];
    textX = kATCardPadding + 64 + 12;
  }
  CGFloat textWidth = kATCardWidth - kATCardPadding - textX;
  CGFloat textTop = top - (blockHeight - 38) / 2;
  _title = ATLabel(14, NSFontWeightSemibold, NSColor.labelColor);
  _title.frame = NSMakeRect(textX, textTop - 20, textWidth, 20);
  _subtitle = ATLabel(12, NSFontWeightRegular, NSColor.secondaryLabelColor);
  _subtitle.frame = NSMakeRect(textX, textTop - 38, textWidth, 17);
  [self addSubview:_title];
  [self addSubview:_subtitle];

  CGFloat below = top - blockHeight - 12;
  if (_showProgress) {
    _bar = [[ATProgressBar alloc]
        initWithFrame:NSMakeRect(kATCardPadding, below - 4, kATCardWidth - 2 * kATCardPadding, 4)];
    [self addSubview:_bar];
    _elapsed = ATLabel(11, NSFontWeightRegular, NSColor.secondaryLabelColor);
    _elapsed.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular];
    _elapsed.frame = NSMakeRect(kATCardPadding, below - 22, 70, 14);
    _duration = ATLabel(11, NSFontWeightRegular, NSColor.secondaryLabelColor);
    _duration.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular];
    _duration.alignment = NSTextAlignmentRight;
    _duration.frame = NSMakeRect(kATCardWidth - kATCardPadding - 70, below - 22, 70, 14);
    [self addSubview:_elapsed];
    [self addSubview:_duration];
  }

  // The buttons sit in one row, centered; the play button is the larger one.
  CGFloat centers[5] = {-112, -56, 0, 56, 112};
  _shuffle = ATButton(tray, [spec[@"shuffleId"] integerValue], 32);
  _previous = ATButton(tray, [spec[@"previous"] integerValue], 36);
  _toggle = ATButton(tray, [spec[@"toggle"] integerValue], 40);
  _next = ATButton(tray, [spec[@"next"] integerValue], 36);
  _repeat = ATButton(tray, [spec[@"repeatId"] integerValue], 32);
  NSArray* buttons = @[ _shuffle, _previous, _toggle, _next, _repeat ];
  for (NSUInteger index = 0; index < buttons.count; index++) {
    NSButton* button = buttons[index];
    NSRect frame = button.frame;
    frame.origin.x = kATCardWidth / 2 + centers[index] - frame.size.width / 2;
    frame.origin.y = 8 + (36 - frame.size.height) / 2;
    button.frame = frame;
    [self addSubview:button];
  }
  _shuffle.toolTip = @"Shuffle";
  _previous.toolTip = @"Previous";
  _next.toolTip = @"Next";
  _previous.image = ATSymbol(@"backward.fill", 18, @"Previous");
  _next.image = ATSymbol(@"forward.fill", 18, @"Next");
  _shuffle.image = ATSymbol(@"shuffle", 14, @"Shuffle");
  _repeat.toolTip = @"Repeat";
  _repeat.image = ATSymbol(@"repeat", 14, @"Repeat");

  [self applySpec:spec];
  return self;
}

- (void)setCover:(NSImage*)image {
  if (self.artwork == nil) return;
  self.artwork.image = image != nil ? image : ATSymbol(@"music.note", 24, nil);
  self.artwork.contentTintColor = image != nil ? nil : NSColor.tertiaryLabelColor;
}

- (void)applySpec:(NSDictionary*)spec {
  id title = spec[@"title"];
  self.title.stringValue = [title isKindOfClass:[NSString class]] ? title : @"";
  id subtitle = spec[@"subtitle"];
  self.subtitle.stringValue = [subtitle isKindOfClass:[NSString class]] ? subtitle : @"";

  // Pictures come only with a new menu; an update leaves the cover alone.
  if (spec[@"artwork"] != nil || self.artwork.image == nil) {
    NSImage* cover = nil;
    id encoded = spec[@"artwork"];
    if ([encoded isKindOfClass:[NSString class]]) {
      NSData* data = [[NSData alloc] initWithBase64EncodedString:encoded options:0];
      if (data != nil) cover = [[NSImage alloc] initWithData:data];
    }
    [self setCover:cover];
  }

  id argb = spec[@"accent"];
  if ([argb isKindOfClass:[NSNumber class]]) {
    uint32_t value = (uint32_t)[argb unsignedLongLongValue];
    self.accent = [NSColor colorWithSRGBRed:((value >> 16) & 0xFF) / 255.0
                                      green:((value >> 8) & 0xFF) / 255.0
                                       blue:(value & 0xFF) / 255.0
                                      alpha:1];
  } else {
    self.accent = nil;
  }
  self.bar.fill = self.accent;
  self.toggle.contentTintColor = self.accent ?: NSColor.labelColor;
  BOOL playing = [spec[@"playing"] boolValue];
  BOOL enabled = [spec[@"enabled"] boolValue];
  self.toggle.image = ATSymbol(playing ? @"pause.circle.fill" : @"play.circle.fill", 34,
                               playing ? @"Pause" : @"Play");
  self.toggle.toolTip = playing ? @"Pause" : @"Play";
  self.shuffle.contentTintColor =
      [spec[@"shuffle"] boolValue] ? (self.accent ?: NSColor.controlAccentColor) : NSColor.secondaryLabelColor;
  NSInteger repeatMode = [spec[@"repeat"] integerValue];
  self.repeat.image = ATSymbol(repeatMode < 0 ? @"repeat.1" : @"repeat", 14,
                               repeatMode < 0 ? @"Repeat track" : @"Repeat");
  self.repeat.toolTip = repeatMode < 0 ? @"Repeat track" : repeatMode > 0 ? @"Repeat all" : @"Repeat off";
  self.repeat.contentTintColor =
      repeatMode != 0 ? (self.accent ?: NSColor.controlAccentColor) : NSColor.secondaryLabelColor;
  for (NSButton* button in @[ self.previous, self.toggle, self.next ]) button.enabled = enabled;

  if (self.showProgress) {
    NSInteger elapsed = [spec[@"elapsed"] integerValue];
    id duration = spec[@"duration"];
    BOOL known = [duration isKindOfClass:[NSNumber class]] && [duration integerValue] > 0;
    self.elapsed.stringValue = enabled ? ATClock(elapsed) : @"";
    self.duration.stringValue = known ? ATClock([duration integerValue]) : @"";
    self.bar.fraction = known ? (CGFloat)elapsed / [duration integerValue] : 0;
    self.bar.hidden = !enabled;
  }
}
@end

static NSMenu* ATBuildMenu(NSArray* items, ATTray* tray) {
  NSMenu* menu = [[NSMenu alloc] initWithTitle:@""];
  // Each item's enabled state is set by the app, not worked out from targets.
  menu.autoenablesItems = NO;
  for (NSDictionary* spec in items) {
    if ([spec[@"separator"] boolValue]) {
      [menu addItem:[NSMenuItem separatorItem]];
      continue;
    }
    NSDictionary* card = spec[@"card"];
    if ([card isKindOfClass:[NSDictionary class]]) {
      NSMenuItem* cardItem = [[NSMenuItem alloc] initWithTitle:@"" action:nil keyEquivalent:@""];
      cardItem.view = [[ATPlayerView alloc] initWithSpec:card tray:tray];
      [menu addItem:cardItem];
      continue;
    }
    NSMenuItem* item = [[NSMenuItem alloc] initWithTitle:ATLabelOf(spec)
                                                  action:nil
                                           keyEquivalent:@""];
    item.enabled = spec[@"enabled"] == nil || [spec[@"enabled"] boolValue];
    item.state = ATStateOf(spec);
    item.image = ATPictureOf(spec);
    id symbol = spec[@"symbol"];
    if ([symbol isKindOfClass:[NSString class]] && [symbol length] > 0) {
      NSAttributedString* titled = ATTitleWithSymbol(ATLabelOf(spec), symbol);
      if (titled != nil) {
        item.attributedTitle = titled;
        item.representedObject = @{@"symbol" : symbol, @"label" : ATLabelOf(spec)};
      }
    }
    NSArray* children = spec[@"items"];
    if ([children isKindOfClass:[NSArray class]] && children.count > 0) {
      item.submenu = ATBuildMenu(children, tray);
    } else {
      item.tag = [spec[@"id"] integerValue];
      item.target = tray;
      item.action = @selector(choose:);
    }
    [menu addItem:item];
  }
  return menu;
}

/// Brings the first items of [menu] up to date with [items] in place: titles,
/// enabled and check states, recursively. Pictures are left as they are, and
/// so is anything past the last of [items].
static void ATUpdateMenu(NSMenu* menu, NSArray* items) {
  NSInteger count = MIN((NSInteger)items.count, menu.numberOfItems);
  for (NSInteger index = 0; index < count; index++) {
    NSDictionary* spec = items[index];
    NSMenuItem* item = [menu itemAtIndex:index];
    if (item.isSeparatorItem || [spec[@"separator"] boolValue]) continue;
    NSDictionary* card = spec[@"card"];
    if ([card isKindOfClass:[NSDictionary class]]) {
      if ([item.view isKindOfClass:[ATPlayerView class]]) {
        [(ATPlayerView*)item.view applySpec:card];
      }
      continue;
    }
    NSString* label = ATLabelOf(spec);
    NSDictionary* titled = item.representedObject;
    if ([titled isKindOfClass:[NSDictionary class]]) {
      // A title with a symbol in front of it: rebuilt only when the text changes.
      if (![titled[@"label"] isEqualToString:label]) {
        NSAttributedString* retitled = ATTitleWithSymbol(label, titled[@"symbol"]);
        if (retitled != nil) item.attributedTitle = retitled;
        item.representedObject = @{@"symbol" : titled[@"symbol"], @"label" : label};
      }
    } else if (![item.title isEqualToString:label]) {
      item.title = label;
    }
    BOOL enabled = spec[@"enabled"] == nil || [spec[@"enabled"] boolValue];
    if (item.enabled != enabled) item.enabled = enabled;
    NSControlStateValue state = ATStateOf(spec);
    if (item.state != state) item.state = state;
    NSArray* children = spec[@"items"];
    if ([children isKindOfClass:[NSArray class]] && item.submenu != nil) {
      ATUpdateMenu(item.submenu, children);
    }
  }
}

static NSArray* ATItemsFromJson(const char* json) {
  if (json == NULL) return nil;
  NSData* data = [NSData dataWithBytes:json length:strlen(json)];
  id items = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  return [items isKindOfClass:[NSArray class]] ? items : nil;
}

/// Creates the status item in the menu bar. Free it with at_dispose.
void* at_create(void) {
  ATTray* tray = [[ATTray alloc] init];
  tray.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
  return (__bridge_retained void*)tray;
}

/// Sets the menu bar picture from PNG bytes, [height] points tall. A
/// [template] picture is drawn in the menu bar's own color.
void at_set_icon(void* handle, const uint8_t* png, int64_t length, double height, int template) {
  ATTray* tray = (__bridge ATTray*)handle;
  NSData* data = [NSData dataWithBytes:png length:(NSUInteger)length];
  NSImage* image = [[NSImage alloc] initWithData:data];
  if (image == nil) return;
  NSSize size = image.size;
  CGFloat width = size.height > 0 ? height * size.width / size.height : height;
  image.size = NSMakeSize(width, height);
  image.template = template != 0;
  tray.statusItem.button.image = image;
}

void at_set_tooltip(void* handle, const char* tooltip) {
  ATTray* tray = (__bridge ATTray*)handle;
  tray.statusItem.button.toolTip = tooltip == NULL ? nil : [NSString stringWithUTF8String:tooltip];
}

void at_set_visible(void* handle, int visible) {
  ATTray* tray = (__bridge ATTray*)handle;
  tray.statusItem.visible = visible != 0;
}

/// Replaces the menu with the one [json] describes. [callback] gets the id of
/// each chosen item.
int at_set_menu(void* handle, const char* json, ATSelectedCallback callback) {
  ATTray* tray = (__bridge ATTray*)handle;
  NSArray* items = ATItemsFromJson(json);
  if (items == nil) return 0;
  tray.callback = callback;
  tray.statusItem.menu = ATBuildMenu(items, tray);
  return 1;
}

/// Updates the first items of the current menu in place from [json].
void at_update_menu(void* handle, const char* json) {
  ATTray* tray = (__bridge ATTray*)handle;
  NSArray* items = ATItemsFromJson(json);
  NSMenu* menu = tray.statusItem.menu;
  if (items != nil && menu != nil) ATUpdateMenu(menu, items);
}

/// Removes the status item and frees the handle.
void at_dispose(void* handle) {
  ATTray* tray = (__bridge_transfer ATTray*)handle;
  if (tray.statusItem != nil) {
    [[NSStatusBar systemStatusBar] removeStatusItem:tray.statusItem];
    tray.statusItem = nil;
  }
  tray.callback = NULL;
}
