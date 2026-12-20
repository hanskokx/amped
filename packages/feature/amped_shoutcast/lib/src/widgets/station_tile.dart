import "package:material_ui/material_ui.dart";

import "../classes/shoutcast_station.dart";
import "../generated/shoutcast_localizations.dart";

/// One station: its picture, name, genre, quality, listeners and, when the
/// directory says, what is playing, with the buttons to play it, add it to
/// the playlist and keep it.
class StationTile extends StatelessWidget {
  const StationTile({
    required this.station,
    required this.favorite,
    required this.onPlay,
    required this.onAdd,
    required this.onFavorite,
    super.key,
  });

  final ShoutcastStation station;
  final bool favorite;
  final ValueChanged<ShoutcastStation> onPlay;
  final ValueChanged<ShoutcastStation> onAdd;
  final ValueChanged<ShoutcastStation> onFavorite;

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    final facts = [
      if (station.genre.isNotEmpty) station.genre,
      if (station.bitrate > 0)
        l10n.shoutcastQuality(station.codec, station.bitrate).trim(),
      if (station.listeners > 0) l10n.shoutcastListeners(station.listeners),
    ].join(" · ");
    return ListTile(
      leading: SizedBox.square(
        dimension: 44,
        child: station.logo == null
            ? const Icon(Icons.radio)
            : Image.network(
                station.logo!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) =>
                    const Icon(Icons.radio),
              ),
      ),
      title: Text(station.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          facts,
          if (station.nowPlaying.isNotEmpty)
            l10n.shoutcastNowPlaying(station.nowPlaying),
        ].where((line) => line.isNotEmpty).join("\n"),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: station.nowPlaying.isNotEmpty,
      onTap: () => onPlay(station),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.shoutcastPlay,
            icon: const Icon(Icons.play_arrow),
            onPressed: () => onPlay(station),
          ),
          IconButton(
            tooltip: l10n.shoutcastAddToPlaylist,
            icon: const Icon(Icons.playlist_add),
            onPressed: () => onAdd(station),
          ),
          IconButton(
            tooltip: favorite
                ? l10n.shoutcastRemoveFavorite
                : l10n.shoutcastAddFavorite,
            icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
            onPressed: () => onFavorite(station),
          ),
        ],
      ),
    );
  }
}
