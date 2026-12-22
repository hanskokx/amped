import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/services.dart";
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
    this.episodes,
    this.description,
    this.collection,
  });

  /// Describes a whole podcast, audiobook or TV show: its name and author,
  /// where it comes from, its length, how many episodes it has and what it
  /// says of itself.
  factory ItemInfo.collection(
    SourceCollection collection, {
    required AppLocalizations text,
    required LibrarySourceManager? sources,
  }) {
    final first = collection.tracks.first.path;
    return ItemInfo(
      location: first,
      source: sourceLabel(first, text, sources),
      server: serverOf(first, sources),
      title: collection.title,
      artist: collection.author,
      length: collection.length,
      episodes: collection.kind == SourceCollectionKind.book
          ? null
          : collection.tracks.length,
      description: collection.description,
      collection: collection,
    );
  }

  /// Describes the item at [location]. [entry] is its playlist entry, when
  /// it is on the playlist, and has the freshest title.
  factory ItemInfo.of(
    String location, {
    required AppLocalizations text,
    required LibrarySourceManager? sources,
    PlaylistEntry? entry,
  }) {
    final tags = sources?.itemOf(location);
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

  /// How many episodes a podcast or TV show has.
  final int? episodes;
  final String? description;

  /// The podcast, audiobook or show this describes, rather than one item.
  final SourceCollection? collection;

  /// Reads the cover of this item: a whole podcast's, book's or show's own,
  /// or the one an item has. [read] gets the cover of a location.
  static Future<Uint8List?> Function(ItemInfo item) coverReader(
    LibrarySourceManager? sources,
    Future<Uint8List?> Function(String location) read,
  ) => (item) {
    final collection = item.collection;
    return collection == null
        ? read(item.location)
        : sources?.collectionCover(collection) ?? Future.value();
  };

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

/// A list of [items], each a card: what the item is at the top, then where
/// it comes from. Values can be selected, and copied with a button.
class ItemInfoList extends StatefulWidget {
  const ItemInfoList({
    required this.items,
    this.readCover,
    this.onUnsubscribe,
    super.key,
  });

  final List<ItemInfo> items;

  /// Reads the cover of a location, shown in place of an icon when there is
  /// one.
  final Future<Uint8List?> Function(ItemInfo item)? readCover;

  /// When not null, an Unsubscribe button below the items, which removes
  /// the subscription the item is about: a whole podcast's info has one,
  /// when the device is subscribed to it, and the list of items does not.
  final VoidCallback? onUnsubscribe;

  @override
  State<ItemInfoList> createState() => _ItemInfoListState();
}

class _ItemInfoListState extends State<ItemInfoList> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => unawaited(
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final Widget content;
    if (items.length == 1) {
      content = _ItemCard(items.single, readCover: widget.readCover);
    } else {
      final text = AppLocalizations.of(context);
      final theme = Theme.of(context);
      content = Column(
        children: [
          Expanded(
            child: PageView(
              key: const ValueKey("item-info-pages"),
              controller: _pages,
              onPageChanged: (page) => setState(() => _page = page),
              children: [
                for (final item in items)
                  _ItemCard(item, readCover: widget.readCover),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: text.itemInfoPrevious,
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _page > 0 ? () => _go(_page - 1) : null,
                ),
                Text(
                  text.itemInfoPosition(_page + 1, items.length),
                  style: theme.textTheme.labelLarge,
                ),
                IconButton(
                  tooltip: text.itemInfoNext,
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _page < items.length - 1
                      ? () => _go(_page + 1)
                      : null,
                ),
              ],
            ),
          ),
        ],
      );
    }
    final onUnsubscribe = widget.onUnsubscribe;
    if (onUnsubscribe == null) return content;
    return Column(
      children: [
        Expanded(child: content),
        _UnsubscribeButton(onPressed: onUnsubscribe),
      ],
    );
  }
}

/// The Unsubscribe button below a subscribed podcast's info: pressing it
/// removes the podcast, after the app's confirmation.
class _UnsubscribeButton extends StatelessWidget {
  const _UnsubscribeButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            icon: const Icon(Icons.remove_circle_outline),
            label: Text(AppLocalizations.of(context).mlMenuUnsubscribe),
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}

class _ItemInfoCard extends StatelessWidget {
  const _ItemInfoCard({required this.item, this.readCover});

  final ItemInfo item;
  final Future<Uint8List?> Function(ItemInfo item)? readCover;

  IconData get _icon {
    switch (item.collection?.kind) {
      case SourceCollectionKind.podcast:
        return Icons.podcasts;
      case SourceCollectionKind.book:
        return Icons.menu_book_outlined;
      case SourceCollectionKind.show:
        return Icons.tv;
      case null:
        break;
    }
    if (SourceLocation.isSource(item.location)) return Icons.cloud_outlined;
    if (item.location.contains("://")) return Icons.podcasts;
    return Icons.audio_file_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final length = item.length;
    final byline = [
      item.artist,
      item.album,
    ].whereType<String>().where((part) => part.isNotEmpty).join(" · ");
    final title = item.title;
    final rows = [
      if (item.episodes case final episodes?)
        (Icons.format_list_numbered, text.itemInfoEpisodes, "$episodes"),
      if (length != null) (Icons.schedule, text.mlColumnLength, _clock(length)),
      (Icons.input, text.fileInfoSource, item.source),
      if (item.server != null)
        (Icons.dns_outlined, text.itemInfoServer, item.server!),
      if (item.description case final description? when description.isNotEmpty)
        (Icons.notes, text.itemInfoDescription, description),
      // A source's own address says nothing to a person.
      if (!SourceLocation.isSource(item.location))
        (Icons.link, text.fileInfoAddress, item.location),
    ];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: colors.primaryContainer,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _Cover(
                  key: ValueKey(item.location),
                  item: item,
                  read: readCover,
                  fallback: _icon,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        title == null || title.isEmpty ? item.location : title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      if (byline.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: SelectableText(
                            byline,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final (icon, label, value) in rows)
            _InfoRow(icon: icon, label: label, value: value),
        ],
      ),
    );
  }

  static String _clock(Duration length) {
    final seconds = (length.inSeconds % 60).toString().padLeft(2, "0");
    return "${length.inMinutes}:$seconds";
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                SelectableText(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
          IconButton(
            tooltip: text.itemInfoCopy,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: value)));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(text.itemInfoCopied(label))),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One item's info card, scrolling and centered.
class _ItemCard extends StatelessWidget {
  const _ItemCard(this.item, {this.readCover});

  final ItemInfo item;
  final Future<Uint8List?> Function(ItemInfo item)? readCover;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _ItemInfoCard(item: item, readCover: readCover),
      ),
    ),
  );
}

/// The artwork of an item, or an icon while it loads or when it has none.
class _Cover extends StatefulWidget {
  const _Cover({
    required this.item,
    required this.read,
    required this.fallback,
    super.key,
  });

  final ItemInfo item;
  final Future<Uint8List?> Function(ItemInfo item)? read;
  final IconData fallback;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final bytes = await widget.read?.call(widget.item);
    if (mounted && bytes != null) setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          bytes,
          key: const ValueKey("item-info-cover"),
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _CoverIcon(widget.fallback),
        ),
      );
    }
    return _CoverIcon(widget.fallback);
  }
}

/// The round icon that stands in for artwork.
class _CoverIcon extends StatelessWidget {
  const _CoverIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 28,
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      child: Icon(icon, size: 28),
    );
  }
}
