import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";

import "mobile_library_page.dart";
import "mobile_scaled_window.dart";
import "mobile_shell.dart";

/// The whole of the Media Library's window, its frame included, in the box
/// the player gives it. A view that draws a frame of its own goes here.
Widget mobileLibraryWindow(MobileShell shell) =>
    FramedLibraryPage(shell: shell);

/// The Media Library's page in the skin's frame.
class FramedLibraryPage extends StatelessWidget {
  const FramedLibraryPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = shell.librarySize;
      final scale = box.maxWidth / size.width;
      return Stack(
        children: [
          ScaledSkinWindow(
            size: size,
            scale: scale,
            child: LibraryWindow(
              host: shell,
              title: shell.localizations.mediaLibrary,
              content: const SizedBox.shrink(),
            ),
          ),
          // Over the frame and not scaled with it, so text stays sharp.
          Positioned(
            left: embedWindowInsets.left * scale,
            top: embedWindowInsets.top * scale,
            right: embedWindowInsets.right * scale,
            bottom: embedWindowInsets.bottom * scale,
            child: ClipRect(child: MobileLibraryContent(shell: shell)),
          ),
        ],
      );
    },
  );
}

/// The Media Library's page, with pages of its own: what is browsed opens in
/// the window, not over the player. It is drawn at the screen's size, not the
/// skin's.
class MobileLibraryContent extends StatefulWidget {
  const MobileLibraryContent({required this.shell, super.key});

  final MobileShell shell;

  @override
  State<MobileLibraryContent> createState() => _MobileLibraryContentState();
}

class _MobileLibraryContentState extends State<MobileLibraryContent> {
  late final ValueNotifier<bool> _canGoBack = widget.shell.libraryCanGoBack;

  @override
  void dispose() {
    // Not now: the player may be building.
    final canGoBack = _canGoBack;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => canGoBack.value = false,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    return NotificationListener<NavigationNotification>(
      // The player's Back goes through these pages first.
      onNotification: (notification) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _canGoBack.value = notification.canHandlePop;
        });
        return true;
      },
      // The window is clear of the screen's edges and of the keyboard.
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: MediaQuery.removePadding(
          context: context,
          removeLeft: true,
          removeTop: true,
          removeRight: true,
          removeBottom: true,
          child: HeroControllerScope.none(
            child: Navigator(
              key: shell.libraryNavigatorKey,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => MobileLibraryPage(shell: shell),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The playing item's cover inside the Album Art window, drawn at the
/// screen's size, not the skin's.
class MobileAlbumArtContent extends StatelessWidget {
  const MobileAlbumArtContent({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shell.albumArt,
    builder: (context, _) => ColoredBox(
      // The playlist's background, as on desktop.
      color: shell.skin?.pledit.normalBg ?? const Color(0xFF000000),
      child: SizedBox.expand(
        child: RawImage(
          image: shell.albumArt.image,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}

/// The Album Art window's frame, whose inside the screen draws over it.
Widget mobileAlbumArtFrame(MobileShell shell) => AlbumArtWindow(
  host: shell,
  title: shell.localizations.albumArt,
  content: const SizedBox.shrink(),
);
