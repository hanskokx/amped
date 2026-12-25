import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

import "select_area.dart";

/// One tile of the [CoverGrid]: an album, podcast, book, show or movie.
@immutable
class CoverItem {
  const CoverItem({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.coverPath,
    required this.picked,
    required this.onTap,
    required this.onPlay,
    required this.onMenu,
    this.pick,
    this.imageUrl,
    this.badge,
  });

  /// Names the tile, to keep its picture while the list changes.
  final String key;
  final String title;
  final String subtitle;

  /// The track whose cover the tile shows, unless [imageUrl] says better
  /// (the picture of a show, a season or an artist).
  final String coverPath;
  final String? imageUrl;

  /// Shown at the right of the line under the title, such as a check mark
  /// for what was watched.
  final String? badge;
  final bool picked;
  final VoidCallback onTap;

  /// Called on a double-click.
  final VoidCallback onPlay;

  /// Called on a right-click.
  final VoidCallback onMenu;

  /// What the tile stands for, for a box drawn over it.
  final BoxPick? pick;
}

/// A scrolling grid of covers with a title and a line under each, in the
/// list's colors; the picked ones are highlighted.
class CoverGrid extends StatefulWidget {
  const CoverGrid({
    required this.items,
    required this.colors,
    required this.controller,
    required this.scrollbar,
    required this.loader,
    this.provider,
    this.tileWidth = defaultTileWidth,
    this.longPressMenu = false,
    super.key,
  });

  final List<CoverItem> items;
  final PlEditConfig colors;
  final ScrollController controller;

  /// The scrollbar beside the grid, for the controller it is given.
  final Widget Function(ScrollController controller) scrollbar;

  /// Reads the cover of the track at a path; null for tiles without covers.
  final Future<Uint8List?> Function(String path)? loader;

  /// Gives the picture at an address.
  final ImageProvider Function(String url)? provider;

  /// Whether a long press opens a tile's menu, as a right-click does.
  final bool longPressMenu;

  /// How wide a tile is at most; the grid fits as many as it can.
  final double tileWidth;

  /// How wide a tile is unless said otherwise, and the least and most the
  /// size can be set to.
  static const double defaultTileWidth = 116;
  static const double minTileWidth = 56;
  static const double maxTileWidth = 220;

  @override
  State<CoverGrid> createState() => _CoverGridState();
}

class _CoverGridState extends State<CoverGrid> {
  /// The room under a cover, for its title and line.
  static const _captions = 36.0;

  /// The pictures read, by track, shared by all grids so that going back to
  /// a view does not read them again.
  static final Map<String, Future<ImageProvider?>> _pictures = {};
  static const _kept = 600;

  Future<ImageProvider?> _picture(CoverItem item) {
    final url = item.imageUrl;
    final provider = widget.provider;
    if (url != null && provider != null) return Future.value(provider(url));
    final path = item.coverPath;
    final loader = widget.loader;
    if (loader == null) return Future.value();
    final known = _pictures.remove(path);
    if (known != null) return _pictures[path] = known;
    if (_pictures.length >= _kept) _pictures.remove(_pictures.keys.first);
    return _pictures[path] = () async {
      try {
        final bytes = await loader(path);
        if (bytes == null) return null;
        return ResizeImage(MemoryImage(bytes), width: 256);
      } on Object {
        return null;
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // As the grid's delegate shares the width out: tiles come out
              // narrower than [CoverGrid.tileWidth], and no taller for it.
              final usable = max(0.0, box.maxWidth - 8);
              final across = max(1, (usable / (widget.tileWidth + 4)).ceil());
              final tile = max(0.0, usable - 4 * (across - 1)) / across;
              return SelectArea(
                controller: widget.controller,
                geometry: TileGeometry(
                  maxWidth: widget.tileWidth,
                  // A cover is as tall as it is wide, over two lines of text.
                  height: (width) => width + _captions,
                  spacing: 4,
                  padding: 4,
                ),
                picks: [for (final item in widget.items) item.pick],
                color: colors.current,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(scrollbars: false, overscroll: false),
                  child: GridView.builder(
                    controller: widget.controller,
                    // Even a few covers can be pulled down, to read the source anew.
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(4),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: widget.tileWidth,
                      mainAxisExtent: tile + _captions,
                      crossAxisSpacing: 4,
                      mainAxisSpacing: 4,
                    ),
                    itemCount: widget.items.length,
                    itemBuilder: (context, index) {
                      final item = widget.items[index];
                      return _Tile(
                        key: ValueKey(item.key),
                        item: item,
                        colors: colors,
                        picture: _picture(item),
                        longPressMenu: widget.longPressMenu,
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(
          width: SkinScrollbar.width,
          child: widget.scrollbar(widget.controller),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.item,
    required this.colors,
    required this.picture,
    required this.longPressMenu,
    super.key,
  });

  final CoverItem item;
  final PlEditConfig colors;
  final Future<ImageProvider?> picture;
  final bool longPressMenu;

  @override
  Widget build(BuildContext context) {
    final picked = item.picked;
    final text = picked ? colors.current : colors.normal;
    TextStyle style(double size, {bool bold = false}) => TextStyle(
      color: text,
      fontSize: size,
      height: 1.15,
      fontWeight: bold ? FontWeight.bold : null,
      fontFamily: colors.fontName.isEmpty ? null : colors.fontName,
      decoration: TextDecoration.none,
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: item.onTap,
        onDoubleTap: item.onPlay,
        onSecondaryTap: item.onMenu,
        onLongPress: longPressMenu ? item.onMenu : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: picked ? colors.selectedBg : null,
            border: Border.all(
              color: picked ? colors.selectedBg : const Color(0x00000000),
              width: 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: FutureBuilder<ImageProvider?>(
                    future: picture,
                    builder: (context, snapshot) {
                      final image = snapshot.data;
                      final placeholder = ColoredBox(
                        color: colors.normal.withAlpha(30),
                        child: Center(
                          child: Text(
                            item.title.isEmpty
                                ? ""
                                : item.title.characters.first.toUpperCase(),
                            style: style(
                              28,
                            ).copyWith(color: colors.normal.withAlpha(120)),
                          ),
                        ),
                      );
                      if (image == null) return placeholder;
                      return Image(
                        image: image,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (context, error, stack) => placeholder,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(11, bold: true),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(10),
                      ),
                    ),
                    if (item.badge != null)
                      Text(item.badge!, maxLines: 1, style: style(10)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
