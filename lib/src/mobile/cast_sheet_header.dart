import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../player/album_art.dart";
import "../player/player_state.dart";

/// What plays, at the top of the phone's cast list: its cover, title and
/// artist.
class CastSheetHeader extends StatelessWidget {
  const CastSheetHeader({required this.player, required this.art, super.key});

  final PlayerState player;
  final NowPlayingArt art;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([player, art]),
      builder: (context, _) {
        final entry = player.playlist.currentEntry;
        if (entry == null) return const SizedBox.shrink();
        final image = art.image;
        final artist = entry.artist;
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Row(
            spacing: 12,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 52,
                  child: image == null
                      ? const PlatformGlyph(Icons.music_note)
                      : RawImage(image: image, fit: BoxFit.cover),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.trackTitle ?? entry.playingTitle,
                      style: text.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (artist != null)
                      Text(
                        artist,
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
