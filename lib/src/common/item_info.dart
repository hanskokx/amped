import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:material_ui/material_ui.dart";

/// What is shown of one item in File Info and Item Information: where it
/// comes from, and what is known of it.
class ItemInfo {
  const ItemInfo({
    required this.location,
    required this.source,
    this.server,
    this.title,
    this.artist,
    this.album,
    this.length,
  });

  /// Describes the item at [location]. [entry] is its playlist entry, when
  /// it is on the playlist, and has the freshest title.
  factory ItemInfo.of(
    String location, {
    required AppLocalizations text,
    required LibrarySourceManager? sources,
    PlaylistEntry? entry,
  }) {
    final tags = sources?.tagsOf(location);
    final title = entry?.trackTitle ?? tags?.title;
    return ItemInfo(
      location: location,
      source: sourceLabel(location, text, sources),
      server: serverOf(location, sources),
      title: title ?? entry?.playingTitle,
      artist: entry?.artist ?? tags?.artist,
      album: entry?.album ?? tags?.album,
      length: entry?.duration ?? tags?.duration,
    );
  }

  final String location;

  /// Where the item comes from: "Local file", "Plex: Living room".
  final String source;

  /// The address of the server or feed of a media source's item.
  final String? server;
  final String? title;
  final String? artist;
  final String? album;
  final Duration? length;

  /// Where the item at [location] comes from, in words.
  static String sourceLabel(
    String location,
    AppLocalizations text,
    LibrarySourceManager? sources,
  ) {
    final parsed = SourceLocation.parse(location);
    if (parsed != null) {
      final config = sources?.remoteOf(parsed.sourceId);
      if (config == null) return text.itemInfoSourceUnknown;
      final type = config.type == RemoteSourceType.podcast
          ? text.itemInfoSourceRss
          : config.type.title(text);
      return text.itemInfoSourceNamed(type, config.name);
    }
    return location.contains("://")
        ? text.itemInfoSourceStream
        : text.itemInfoSourceLocal;
  }

  /// The address of the server or feed that [location]'s source is.
  static String? serverOf(String location, LibrarySourceManager? sources) {
    final parsed = SourceLocation.parse(location);
    return parsed == null ? null : sources?.remoteOf(parsed.sourceId)?.server;
  }
}

/// A list of [items], each with what is known of it, as text that can be
/// selected.
class ItemInfoList extends StatelessWidget {
  const ItemInfoList({required this.items, super.key});

  final List<ItemInfo> items;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 32),
      itemBuilder: (context, index) {
        final item = items[index];
        final length = item.length;
        final rows = [
          (text.tagTitle, item.title),
          (text.tagArtist, item.artist),
          (text.tagAlbum, item.album),
          (text.mlColumnLength, length == null ? null : _clock(length)),
          (text.fileInfoSource, item.source),
          (text.itemInfoServer, item.server),
          // A source's own address says nothing to a person.
          (
            text.fileInfoAddress,
            SourceLocation.isSource(item.location) ? null : item.location,
          ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, value) in rows)
              if (value != null && value.isNotEmpty) ...[
                Text(label, style: theme.textTheme.labelSmall),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectableText(value),
                ),
              ],
          ],
        );
      },
    );
  }

  static String _clock(Duration length) {
    final seconds = (length.inSeconds % 60).toString().padLeft(2, "0");
    return "${length.inMinutes}:$seconds";
  }
}
