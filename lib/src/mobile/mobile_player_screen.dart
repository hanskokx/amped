import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "mobile_backdrop.dart";
import "mobile_shell.dart";
import "mobile_visualizer.dart";

/// How the windows fit a space. A tall screen stacks them in one column; a
/// wide one puts the main window and equalizer beside the playlist editor.
@immutable
class PlayerLayout {
  const PlayerLayout({
    required this.wide,
    required this.scale,
    required this.width,
    required this.sideWidth,
    required this.height,
  });

  /// Fits windows as wide as [width] skin pixels into [available]. On a
  /// phone they fill it: the windows are as wide as a portrait screen unless
  /// it is too short for the main window, equalizer and least playlist. On a
  /// [large] screen, such as a tablet's, they stop growing at [maximumScale]
  /// and at a size of their own, with room left around them. The scale
  /// doesn't depend on what is open or shaded, so the windows don't change
  /// size.
  factory PlayerLayout.fit(
    Size available, {
    required double width,
    bool large = false,
  }) {
    final wide = available.width > available.height;
    // Both of the windows of a fixed size, one above the other.
    final pair = SkinWindow.main.defaultSize.height * 2;
    final columns = wide ? 2 : 1;
    final tallest = wide ? pair : pair + minimumPlaylistHeight;
    var scale = min(
      available.width / (width * columns),
      available.height / tallest,
    );
    if (large) scale = min(scale, maximumScale);
    // A hair more, so a size the scale was taken from doesn't round down.
    final room = (available.height / scale + 0.001).floorToDouble();
    final height = !large ? room : min(room, wide ? pair : pair * 2);
    var sideWidth = width;
    if (wide && !large) {
      // The playlist takes the width left over, in the steps its frame is
      // drawn in.
      final spare = available.width / scale + 0.001 - width * 2;
      sideWidth += max(0, (spare / _widthStep).floor()) * _widthStep;
    }
    return PlayerLayout(
      wide: wide,
      scale: scale,
      width: width,
      sideWidth: sideWidth,
      height: height,
    );
  }

  /// How far the windows grow on a large screen: the classic double size.
  static const double maximumScale = 2;

  static const double _widthStep = 25;

  /// The shortest side from which a screen counts as large.
  static const double largeSide = 600;

  /// The least height the playlist editor draws at, with room for its popup
  /// buttons.
  static final double minimumPlaylistHeight =
      SkinWindow.minResizableSize.height;

  /// The least height the visualizer's window is worth showing at: its frame,
  /// its buttons and a strip of picture.
  static const double minimumVisHeight = 66;

  final bool wide;
  final double scale;

  /// The width of the main window's column and, when [wide], of the one
  /// beside it, in skin pixels.
  final double width, sideWidth;

  /// The height the windows have to fill, in skin pixels.
  final double height;

  /// All the windows take, on the screen.
  Size get size => Size(wide ? width + sideWidth : width, height) * scale;
}

/// The player: the main window, equalizer and playlist editor, and the
/// visualizer if it was opened, over the glow of the app's icon. The main
/// window's menu button leads to the rest.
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
        child: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: Stack(
            children: [
              const Positioned.fill(child: IconGradient()),
              Positioned.fill(
                child: SafeArea(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([shell, shell.skins]),
                    builder: (context, _) =>
                        _Windows(shell: shell, large: large),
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

class _Windows extends StatefulWidget {
  const _Windows({required this.shell, required this.large});

  final MobileShell shell;
  final bool large;

  @override
  State<_Windows> createState() => _WindowsState();
}

class _WindowsState extends State<_Windows> {
  /// By window, so each keeps its state (such as how far the playlist is
  /// scrolled) when turning the screen moves it.
  final Map<SkinWindow, GlobalKey> _keys = {};

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    return LayoutBuilder(
      builder: (context, constraints) {
        final player = shell.player;
        final main = shell.baseSize(SkinWindow.main);
        final layout = PlayerLayout.fit(
          constraints.biggest,
          width: main.width,
          large: widget.large,
        );
        final eqHeight = player.eqOpen
            ? shell.baseSize(SkinWindow.eq).height
            : 0.0;
        final playlistFills = player.plOpen && !player.plShade;
        final shadedPlaylist = player.plOpen && player.plShade
            ? SkinWindow.shadeHeight
            : 0.0;
        // What is left under the main window and equalizer, and when they
        // are in a column of their own, what that column and the other have.
        final under = max(0.0, layout.height - main.height - eqHeight);
        final rest = layout.wide
            ? layout.height - shadedPlaylist
            : max(0.0, under - shadedPlaylist);
        // The windows of a column share a width, which a skin may make
        // other than 275.
        final sideWidth = layout.wide ? layout.sideWidth : main.width;
        // The open visualizer takes what a shaded or closed playlist leaves,
        // or when wide the room under the main window and equalizer. With
        // neither, it takes half of the playlist's.
        final visOpen = shell.visOpen;
        const least = PlayerLayout.minimumVisHeight;
        var visInRest = visOpen && !playlistFills && rest >= least;
        final visUnder = visOpen && !visInRest && layout.wide && under >= least;
        var playlistHeight = layout.wide
            ? layout.height
            : max(PlayerLayout.minimumPlaylistHeight, rest);
        var visHeight = rest;
        if (visOpen &&
            !visUnder &&
            playlistFills &&
            rest >= PlayerLayout.minimumPlaylistHeight + least) {
          visInRest = true;
          visHeight = max(
            least,
            min(
              (rest / 2).floorToDouble(),
              rest - PlayerLayout.minimumPlaylistHeight,
            ),
          );
          playlistHeight = rest - visHeight;
        }
        shell.playlistSize = Size(sideWidth, playlistHeight);
        if (visInRest) shell.visSize = Size(sideWidth, visHeight);
        if (visUnder) shell.visSize = Size(main.width, under);
        shell.visualizer.show(visInRest || visUnder);

        Widget scaled(SkinWindow which, Size size, Widget child) =>
            _ScaledWindow(
              key: _keys[which] ??= GlobalKey(),
              size: size,
              scale: layout.scale,
              child: child,
            );
        Widget window(SkinWindow which, Widget child) => scaled(
          which,
          shell.baseSize(which),
          _TitleDoubleTap(shell: shell, window: which, child: child),
        );
        Widget column(double width, List<Widget> children) => SizedBox(
          width: width * layout.scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        );

        final fixed = [
          window(SkinWindow.main, MainWindowView(host: shell)),
          if (player.eqOpen) window(SkinWindow.eq, EqWindow(host: shell)),
        ];
        final playlist = [
          if (player.plOpen) window(SkinWindow.pl, PlWindow(host: shell)),
        ];
        Widget vis() => scaled(
          SkinWindow.vis,
          shell.visSize,
          MobileVisWindow(shell: shell),
        );

        return Align(
          // A phone held upright has its windows from the top.
          alignment: layout.wide || widget.large
              ? Alignment.center
              : Alignment.topCenter,
          child: SizedBox.fromSize(
            size: layout.size,
            child: ClassicHandheld(
              child: layout.wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        column(main.width, [...fixed, if (visUnder) vis()]),
                        column(sideWidth, [
                          ...playlist,
                          if (visInRest) vis(),
                        ]),
                      ],
                    )
                  : Align(
                      alignment: Alignment.topCenter,
                      child: column(main.width, [
                        ...fixed,
                        ...playlist,
                        if (visInRest) vis(),
                      ]),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// A double tap on a window's title bar shades or unshades it, as a double
/// click does on desktop. It keeps clear of the title bar's buttons.
class _TitleDoubleTap extends StatelessWidget {
  const _TitleDoubleTap({
    required this.shell,
    required this.window,
    required this.child,
  });

  final MobileShell shell;
  final SkinWindow window;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = shell.baseSize(window).width;
    // A shaded main window and equalizer have controls along most of theirs.
    final (left, right) = switch (window) {
      SkinWindow.main when shell.player.windowShade => (32.0, 74.0),
      SkinWindow.eq when shell.player.eqShade => (4.0, 58.0),
      _ => (32.0, width - 45),
    };
    return Stack(
      children: [
        child,
        Positioned(
          key: ValueKey("title-${window.name}"),
          left: left,
          top: 0,
          width: right - left,
          height: SkinWindow.shadeHeight,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTap: () => shell.toggleShade(window),
          ),
        ),
      ],
    );
  }
}

/// A classic window drawn at its skin size and scaled up to the screen.
class _ScaledWindow extends StatelessWidget {
  const _ScaledWindow({
    required this.size,
    required this.scale,
    required this.child,
    super.key,
  });

  final Size size;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size * scale,
      // Scaled as a picture, as the desktop's windows are.
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.topLeft,
        filterQuality: FilterQuality.none,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: ClipRect(child: SkinButtonScope(child: child)),
        ),
      ),
    );
  }
}
