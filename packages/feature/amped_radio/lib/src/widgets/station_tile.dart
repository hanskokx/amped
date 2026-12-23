import "dart:async";

import "package:material_ui/material_ui.dart";

import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";

/// One station: its picture, name, genre and quality, with the buttons to
/// play it, add it to the playlist and keep it. A right click or a long press
/// opens the same choices as a menu.
class StationTile extends StatelessWidget {
  const StationTile({
    required this.station,
    required this.favorite,
    required this.onPlay,
    required this.onAdd,
    required this.onFavorite,
    super.key,
  });

  final RadioStation station;
  final bool favorite;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;
  final ValueChanged<RadioStation> onFavorite;

  /// Opens the menu of what can be done with the station at [position].
  Future<void> _openMenu(BuildContext context, Offset position) async {
    final l10n = RadioLocalizations.of(context);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<_Choice>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size.square(1),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(value: _Choice.play, child: Text(l10n.radioPlay)),
        PopupMenuItem(
          value: _Choice.add,
          child: Text(l10n.radioAddToPlaylist),
        ),
        PopupMenuItem(
          value: _Choice.favorite,
          child: Text(
            favorite ? l10n.radioRemoveFavorite : l10n.radioAddFavorite,
          ),
        ),
      ],
    );
    switch (choice) {
      case _Choice.play:
        onPlay(station);
      case _Choice.add:
        onAdd(station);
      case _Choice.favorite:
        onFavorite(station);
      case null:
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RadioLocalizations.of(context);
    final facts = [
      if (station.genre.isNotEmpty) station.genre,
      if (station.bitrate > 0)
        l10n.radioQuality(station.codec, station.bitrate).trim(),
    ].join(" · ");
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapUp: (details) =>
          unawaited(_openMenu(context, details.globalPosition)),
      onLongPressStart: (details) =>
          unawaited(_openMenu(context, details.globalPosition)),
      child: ListTile(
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
        subtitle: Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => onPlay(station),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.radioPlay,
              icon: const Icon(Icons.play_arrow),
              onPressed: () => onPlay(station),
            ),
            IconButton(
              tooltip: l10n.radioAddToPlaylist,
              icon: const Icon(Icons.playlist_add),
              onPressed: () => onAdd(station),
            ),
            IconButton(
              tooltip: favorite
                  ? l10n.radioRemoveFavorite
                  : l10n.radioAddFavorite,
              icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
              onPressed: () => onFavorite(station),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a station's menu offers.
enum _Choice { play, add, favorite }
