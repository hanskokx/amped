import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";

import "mobile_library_view.dart";
import "mobile_shell.dart";

/// The whole of the Media Library's window, its frame included, in the box
/// the player gives it.
Widget mobileLibraryWindow(MobileShell shell) =>
    MobileLibraryView(shell: shell);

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
