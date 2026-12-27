import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "mobile_backdrop.dart";
import "mobile_shell.dart";
import "mobile_window_stack_view.dart";

/// How the windows fit a space.
@immutable
class PlayerLayout {
  const PlayerLayout({
    required this.wide,
    required this.large,
    required this.scale,
    required this.width,
    required this.sideWidth,
    required this.height,
    required this.fill,
  });

  /// Fits windows as wide as [width] skin pixels into [available]. A phone
  /// held upright has one column of them, as wide as the screen, which
  /// scrolls. Turned, it has two. So does anything wider than it is tall only
  /// if it is [leastTurnedWidth] across: a split screen's half is about
  /// square, and has one column. A column shrinks only where there isn't the
  /// height for the main window. A [large] screen, such as a tablet's, always
  /// has room for two columns; its windows stop growing at [maximumScale],
  /// with room left around them. The scale doesn't depend on what is open or
  /// shaded, so the windows don't change size.
  factory PlayerLayout.fit(
    Size available, {
    required double width,
    bool large = false,
  }) {
    final wide =
        available.width > available.height &&
        (large || available.width >= leastTurnedWidth);
    // Both of the windows of a fixed size, one above the other.
    final pair = SkinWindow.main.defaultSize.height * 2;
    final columns = wide || large ? 2 : 1;
    final tallest = wide || large ? pair : SkinWindow.main.defaultSize.height;
    var scale = min(
      available.width / (width * columns),
      available.height / tallest,
    );
    if (large) scale = min(scale, maximumScale);
    // A hair more, so a size the scale was taken from doesn't round down.
    final room = (available.height / scale + 0.001).floorToDouble();
    final fill = !large ? room : min(room, wide ? pair : pair * 2);
    var sideWidth = width;
    if (wide && !large) {
      // The playlist takes the width left over, in the steps its frame is
      // drawn in.
      final spare = available.width / scale + 0.001 - width * 2;
      sideWidth += max(0, (spare / widthStep).floor()) * widthStep;
    }
    return PlayerLayout(
      wide: wide,
      large: large,
      scale: scale,
      width: width,
      sideWidth: sideWidth,
      height: room,
      fill: fill,
    );
  }

  /// The narrowest a phone's screen gets two columns at: below it, each would
  /// be smaller than the classic windows were drawn.
  static final double leastTurnedWidth = SkinWindow.main.defaultSize.width * 2;

  /// How far the windows grow on a large screen: the classic double size.
  static const double maximumScale = 2;

  /// The steps a resizable window's width goes in, as its frame is drawn.
  static const double widthStep = 25;

  /// The shortest side from which a screen counts as large.
  static const double largeSide = 600;

  /// The least height the playlist editor draws at, with room for its popup
  /// buttons.
  static final double minimumPlaylistHeight =
      SkinWindow.minResizableSize.height;

  /// The visualizer's height: a picture under its frame and buttons.
  static const double visHeight = 145;

  final bool wide, large;
  final double scale;

  /// The width of the main window's column and of those beside it, in skin
  /// pixels.
  final double width, sideWidth;

  /// The height of the screen, in skin pixels: what a column holds, and how
  /// much of it a playlist with no size of its own fills.
  final double height, fill;

  /// Whether the windows are in one column, which scrolls down. Otherwise
  /// the columns go across.
  bool get singleColumn => !wide && !large;

  /// What the first screen of windows takes.
  Size get size => Size(singleColumn ? width : width + sideWidth, fill) * scale;
}

/// The player: the main window, equalizer and playlist editor, and what
/// else was opened (visualizer, album art, Media Library), over the glow of
/// the app's icon. The main window's menu button leads to the rest. A long
/// press on a window's title bar picks it up to move it.
class MobilePlayerScreen extends StatelessWidget {
  const MobilePlayerScreen({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    final large =
        MediaQuery.sizeOf(context).shortestSide >= PlayerLayout.largeSide;
    return ListenableBuilder(
      listenable: shell.player.playlist,
      // Back first unpicks what is picked in the playlist.
      builder: (context, child) => PopScope(
        canPop: shell.player.playlist.selected.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) shell.player.playlist.selectNone();
        },
        child: child!,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // The gradient's edges are dark in both of its colorings.
        value: SystemUiOverlayStyle.light,
        child: PlatformScaffold(
          backgroundColor: const Color(0xFF000000),
          // A keyboard must not change the windows' size.
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              const Positioned.fill(child: IconGradient()),
              Positioned.fill(
                // The windows run to the bottom edge, under the home
                // indicator; the stack keeps their places above it.
                child: SafeArea(
                  bottom: false,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      shell,
                      shell.skins,
                      shell.windows,
                    ]),
                    // The windows are the skin's, not the platform's.
                    builder: (context, _) => PlatformLookScope(
                      look: PlatformLook.amped,
                      child: MobileWindowStackView(shell: shell, large: large),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
