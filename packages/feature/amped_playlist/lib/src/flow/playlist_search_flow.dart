import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

import "../classes/playlist.dart";
import "../screens/playlist_search_page.dart";

/// Jump to file (J): the way into the dialog that narrows the playlist to
/// the entries whose title, tags or file name match what is typed, drawn in
/// the skin. The host owns the [playlist] and the [skin] it is drawn in, and
/// says what playing a match and closing the dialog mean.
class PlaylistSearchFlow extends StatelessWidget {
  const PlaylistSearchFlow({
    required this.playlist,
    required this.skin,
    required this.onPlay,
    required this.onClose,
    super.key,
  });

  /// The playlist the search narrows.
  final Playlist playlist;

  /// The skin the dialog is drawn in.
  final ClassicSkinData skin;

  /// Plays the entry at an index of the playlist.
  final void Function(int index) onPlay;

  /// The dialog has done its work.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => PlaylistSearchPage(
    playlist: playlist,
    skin: skin,
    onPlay: onPlay,
    onClose: onClose,
  );
}
