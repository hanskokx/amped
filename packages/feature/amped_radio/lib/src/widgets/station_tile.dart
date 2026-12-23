import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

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
    this.onShowChoices,
    super.key,
  });

  final RadioStation station;
  final bool favorite;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;
  final ValueChanged<RadioStation> onFavorite;

  /// Shows the menu natively, for a window that has no [Navigator] to open
  /// one in.
  final void Function(List<NativeMenuItem> choices)? onShowChoices;

  /// Opens the menu of what can be done with the station at [position].
  Future<void> _openMenu(BuildContext context, Offset position) async {
    final l10n = RadioLocalizations.of(context);
    final choices = [
      (l10n.radioPlay, () => onPlay(station)),
      (l10n.radioAddToPlaylist, () => onAdd(station)),
      (
        favorite ? l10n.radioRemoveFavorite : l10n.radioAddFavorite,
        () => onFavorite(station),
      ),
    ];
    if (onShowChoices case final show?) {
      show([
        for (final (label, choose) in choices)
          NativeMenuItem(label: label, onSelected: choose),
      ]);
      return;
    }
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choose = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size.square(1),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final (label, choose) in choices)
          PopupMenuItem(value: choose, child: Text(label)),
      ],
    );
    choose?.call();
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
