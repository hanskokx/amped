import "dart:ui";

/// The `filterQuality` for the `Transform.scale` that enlarges a skin's
/// window to the UI scale, on a screen with [devicePixelRatio].
///
/// With a filter quality, Flutter draws the contents at the screen's pixel
/// ratio and then enlarges that picture. At a whole ratio the enlarged picture
/// keeps the original's hard pixels, [FilterQuality.none]. At a fraction,
/// such as 150%, the first step already gives the skin's pixels uneven widths,
/// which enlarging only magnifies: doubled, they were 2 or 4 screen pixels
/// wide where each should be 3. So there is no filter quality then, and the
/// contents are drawn at the final size in one step.
FilterQuality? skinFilterQuality(double devicePixelRatio) =>
    devicePixelRatio == devicePixelRatio.roundToDouble()
    ? FilterQuality.none
    : null;
