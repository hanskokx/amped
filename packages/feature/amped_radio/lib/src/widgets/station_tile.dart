import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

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
    this.stationItems,
    super.key,
  });

  final RadioStation station;
  final bool favorite;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;
  final ValueChanged<RadioStation> onFavorite;

  /// What the host adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  /// Opens the menu of what can be done with the station at [position].
  Future<void> _openMenu(BuildContext context, Offset position) async {
    final l10n = RadioLocalizations.of(context);
    final extra = stationItems?.call(station) ?? const <NativeMenuItem>[];
    final choice = await _show<Object>(context, position, [
      PlatformPopupMenuItem(value: _Choice.play, child: Text(l10n.radioPlay)),
      PlatformPopupMenuItem(
        value: _Choice.add,
        child: Text(l10n.radioAddToPlaylist),
      ),
      PlatformPopupMenuItem(
        value: _Choice.favorite,
        child: Text(
          favorite ? l10n.radioRemoveFavorite : l10n.radioAddFavorite,
        ),
      ),
      if (extra.isNotEmpty) const PlatformPopupMenuDivider(),
      for (final item in extra) _entry(item),
    ]);
    switch (choice) {
      case _Choice.play:
        onPlay(station);
      case _Choice.add:
        onAdd(station);
      case _Choice.favorite:
        onFavorite(station);
      case final NativeMenuItem item when item.children.isNotEmpty:
        if (!context.mounted) return;
        final picked = await _show<NativeMenuItem>(context, position, [
          for (final child in item.children) _entry(child),
        ]);
        picked?.onSelected?.call();
      case final NativeMenuItem item:
        item.onSelected?.call();
    }
  }

  Future<T?> _show<T>(
    BuildContext context,
    Offset position,
    List<PopupMenuEntry<T>> items,
  ) {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    return showPlatformMenu<T>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size.square(1),
        Offset.zero & overlay.size,
      ),
      items: items,
    );
  }

  /// [item] of the host's, which opens a menu of its own if it has children.
  PopupMenuItem<NativeMenuItem> _entry(NativeMenuItem item) =>
      PlatformPopupMenuItem(
        value: item,
        child: item.children.isEmpty
            ? Text(item.label)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.label),
                  const PlatformGlyph(Icons.chevron_right, size: 18),
                ],
              ),
      );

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
      child: PlatformListTile(
        leading: SizedBox.square(
          dimension: 44,
          child: station.logo == null
              ? const PlatformGlyph(Icons.radio)
              : Image.network(
                  station.logo!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) =>
                      const PlatformGlyph(Icons.radio),
                ),
        ),
        title: Text(station.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => onPlay(station),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlatformIconButton(
              tooltip: l10n.radioPlay,
              icon: const PlatformGlyph(Icons.play_arrow),
              onPressed: () => onPlay(station),
            ),
            PlatformIconButton(
              tooltip: l10n.radioAddToPlaylist,
              icon: const PlatformGlyph(Icons.playlist_add),
              onPressed: () => onAdd(station),
            ),
            PlatformIconButton(
              tooltip: favorite
                  ? l10n.radioRemoveFavorite
                  : l10n.radioAddFavorite,
              icon: PlatformGlyph(
                favorite ? Icons.favorite : Icons.favorite_border,
              ),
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
