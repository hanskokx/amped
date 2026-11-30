import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";

import "mobile_library_page.dart";
import "mobile_shell.dart";

/// What the Media Library's window shows.
Widget mobileLibraryContent(MobileShell shell) =>
    MobileLibraryPage(shell: shell);

/// The Media Library inside its window's frame, with pages of its own: what
/// is browsed opens in the window, not over the player. It is drawn at the
/// screen's size, not the skin's.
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
                builder: (_) => mobileLibraryContent(shell),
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

/// The frame of the Media Library's or Album Art window, whose inside the
/// screen draws over it.
Widget mobileEmbedFrame(MobileShell shell, {required bool library}) => library
    ? LibraryWindow(
        host: shell,
        title: shell.localizations.mediaLibrary,
        content: const SizedBox.shrink(),
      )
    : AlbumArtWindow(
        host: shell,
        title: shell.localizations.albumArt,
        content: const SizedBox.shrink(),
      );
