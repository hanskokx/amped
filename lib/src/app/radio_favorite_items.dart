import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_radio/amped_radio.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:window_dock/window_dock.dart" show NativeMenuItem;

/// The choice a playlist's menu offers for the entries that are radio
/// streams: keep them as favorites of the radio, or let them go when they all
/// are. Empty when none of [entries] is a stream.
List<NativeMenuItem> radioFavoriteMenuItems(
  RadioBloc radio,
  String localeName,
  Iterable<PlaylistEntry> entries,
) {
  final stations = [
    for (final entry in entries)
      if (RadioStation.isStream(entry.location) &&
          SourceLocation.parse(entry.location) == null)
        radio.stationFor(entry.location, title: entry.title),
  ];
  if (stations.isEmpty) return const [];
  final text = lookupRadioLocalizations(Locale(localeName.split("_").first));
  final kept = stations.every(radio.state.isFavorite);
  return [
    NativeMenuItem(
      label: kept ? text.radioRemoveFavorite : text.radioAddFavorite,
      onSelected: () => radio.add(
        kept ? RadioStationsDropped(stations) : RadioStationsKept(stations),
      ),
    ),
  ];
}
