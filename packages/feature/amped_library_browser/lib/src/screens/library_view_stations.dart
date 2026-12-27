import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";
import "../widgets/empty_note.dart";
import "../widgets/menu_heading.dart";
import "library_view.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_podcast.dart" show libraryHeaderHeight;
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// One radio station as the library lists it.
@immutable
class Station {
  const Station({
    required this.id,
    required this.name,
    this.genre = "",
    this.quality = "",
    this.bitrate = 0,
    this.image,
    this.favorite = false,
  });

  final String id;
  final String name;
  final String genre;

  /// The format and bitrate, in words; [bitrate] is what they sort by.
  final String quality;
  final int bitrate;

  /// The address of the station's logo.
  final String? image;
  final bool favorite;
}

/// An entry of the pane beside the stations: a list to pick, or, with no
/// [onTap], a heading over those below.
@immutable
class StationChoice {
  const StationChoice(
    this.label, {
    this.icon,
    this.selected = false,
    this.onTap,
  });

  final String label;

  /// Marks an entry that is not one of a group below a heading.
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
}

/// What a page of the library's own draws with: given to the pages of the
/// sources that bring one.
class LibraryPageScope extends InheritedWidget {
  const LibraryPageScope({
    super.key,
    required this.host,
    required super.child,
  });

  final LayoutHost host;

  @override
  bool updateShouldNotify(LibraryPageScope old) => true;
}

/// What the columns of the station list sort by.
enum _Column { name, genre, quality, favorite }

/// Radio stations in the library's own look: its toolbar, the lists to pick
/// from in a pane, and the stations as a table or a grid of logos. A click
/// picks a station and a double-click plays it; by touch a tap plays.
class StationPage extends StatefulWidget {
  const StationPage({
    super.key,
    required this.stations,
    required this.search,
    required this.searchHint,
    required this.onPlay,
    required this.onAdd,
    required this.onFavorite,
    required this.playLabel,
    required this.addLabel,
    required this.favoriteLabel,
    required this.unfavoriteLabel,
    this.menuItems,
    this.choices = const [],
    this.loading = false,
    this.message,
    this.retryLabel,
    this.onRetry,
  });

  final List<Station> stations;
  final TextEditingController search;
  final String searchHint;
  final ValueChanged<Station> onPlay;
  final ValueChanged<Station> onAdd;
  final ValueChanged<Station> onFavorite;
  final String playLabel;
  final String addLabel;
  final String favoriteLabel;
  final String unfavoriteLabel;

  /// What the app adds to a station's menu.
  final List<NativeMenuItem> Function(Station station)? menuItems;

  /// The lists to pick from; no pane without any.
  final List<StationChoice> choices;
  final bool loading;

  /// Why there are no stations: none found, or the directory's failure.
  final String? message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  State<StationPage> createState() => _StationPageState();
}

class _StationPageState extends State<StationPage> {
  final _searchFocus = FocusNode();
  final _focus = FocusNode();
  final _rows = ScrollController();
  final _grid = ScrollController();

  String? _picked;

  /// Null for the order the stations came in.
  _Column? _sort;
  bool _ascending = true;

  @override
  void dispose() {
    _searchFocus.dispose();
    _focus.dispose();
    _rows.dispose();
    _grid.dispose();
    super.dispose();
  }

  List<Station> get _sorted {
    final column = _sort;
    if (column == null) return widget.stations;
    Comparable<Object> key(Station s) => switch (column) {
      _Column.name => s.name.toLowerCase(),
      _Column.genre => s.genre.toLowerCase(),
      _Column.quality => s.bitrate,
      // Favorites first.
      _Column.favorite => s.favorite ? 0 : 1,
    };
    return [...widget.stations]..sort((a, b) {
      final order = key(a).compareTo(key(b));
      return _ascending ? order : -order;
    });
  }

  /// Ascending, then descending, then back to the order they came in.
  void _sortBy(_Column column) => setState(() {
    if (_sort != column) {
      _sort = column;
      _ascending = true;
    } else if (_ascending) {
      _ascending = false;
    } else {
      _sort = null;
    }
  });

  void _pick(Station station) {
    _focus.requestFocus();
    setState(() => _picked = station.id);
  }

  void _menu(LayoutHost host, Station station) {
    _pick(station);
    final extra = widget.menuItems?.call(station) ?? const <NativeMenuItem>[];
    final items = [
      NativeMenuItem(
        label: widget.playLabel,
        onSelected: () => widget.onPlay(station),
      ),
      NativeMenuItem(
        label: widget.addLabel,
        onSelected: () => widget.onAdd(station),
      ),
      NativeMenuItem(
        label: station.favorite ? widget.unfavoriteLabel : widget.favoriteLabel,
        onSelected: () => widget.onFavorite(station),
      ),
      if (extra.isNotEmpty) const NativeMenuItem.separator(),
      ...extra,
    ];
    if (host.view.onShowHeadedChoices case final show?) {
      // Its logo, genre, and the format and bitrate it plays at.
      final url = station.image;
      show(
        MenuHeading(
          title: station.name,
          fallback: Icons.radio,
          picture: url == null
              ? null
              : Future.value(host.view.coverProvider(url)),
          lines: [station.genre, station.quality],
        ),
        items,
      );
    } else {
      host.view.onShowChoices?.call(items);
    }
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final stations = _sorted;
    final at = stations.indexWhere((s) => s.id == _picked);
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter && at >= 0) {
      widget.onPlay(stations[at]);
      return KeyEventResult.handled;
    }
    final step = key == LogicalKeyboardKey.arrowDown
        ? 1
        : key == LogicalKeyboardKey.arrowUp
        ? -1
        : 0;
    if (step == 0 || stations.isEmpty) return KeyEventResult.ignored;
    final next = (at + step).clamp(0, stations.length - 1);
    setState(() => _picked = stations[next].id);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final host = context
        .dependOnInheritedWidgetOfExactType<LibraryPageScope>()!
        .host;
    final view = host.view;
    final colors = view.colors;
    final l10n = LibraryBrowserLocalizations.of(context);
    final settings = host.viewSettings;
    final covers = settings.stationLayout == MusicLayout.covers;
    final size = host.coverSize("stations", CoverGrid.defaultTileWidth);
    final stations = _sorted;
    final Widget content;
    if (widget.loading) {
      content = Center(
        child: Text(
          l10n.mlStationsLoading,
          style: TextStyle(color: colors.normal),
        ),
      );
    } else if (widget.message case final message?) {
      content = DefaultTextStyle.merge(
        style: TextStyle(color: colors.normal),
        child: EmptyNote(
          message,
          actions: [
            if (widget.onRetry case final retry?)
              OutlinedIconButton(
                colors: colors,
                icon: Icons.refresh,
                label: widget.retryLabel!,
                onTap: retry,
              ),
          ],
        ),
      );
    } else if (covers) {
      content = CoverGrid(
        longPressMenu: view.touch,
        colors: colors,
        controller: _grid,
        loader: null,
        provider: view.coverProvider,
        tileWidth: size,
        scrollbar: (controller) => ListScrollbar(
          skin: view.skin,
          colors: colors,
          controller: controller,
        ),
        items: [
          for (final station in stations)
            CoverItem(
              key: station.id,
              title: station.name,
              subtitle: station.genre,
              coverPath: station.id,
              imageUrl: station.image,
              badge: station.favorite ? "♥" : null,
              picked: station.id == _picked,
              onTap: () => view.touch ? widget.onPlay(station) : _pick(station),
              onPlay: () => widget.onPlay(station),
              onMenu: () => _menu(host, station),
            ),
        ],
      );
    } else {
      content = Column(
        children: [
          SizedBox(
            height: libraryHeaderHeight,
            child: Padding(
              padding: const EdgeInsets.only(right: SkinScrollbar.width),
              child: _Cells(
                touch: view.touch,
                name: _Heading(
                  l10n.mlStation,
                  colors: colors,
                  arrow: _sort == _Column.name ? _ascending : null,
                  onTap: () => _sortBy(_Column.name),
                ),
                genre: _Heading(
                  l10n.mlStationGenre,
                  colors: colors,
                  arrow: _sort == _Column.genre ? _ascending : null,
                  onTap: () => _sortBy(_Column.genre),
                ),
                quality: _Heading(
                  l10n.mlStationQuality,
                  colors: colors,
                  arrow: _sort == _Column.quality ? _ascending : null,
                  onTap: () => _sortBy(_Column.quality),
                ),
                favorite: view.touch
                    ? null
                    : Semantics(
                        button: true,
                        label: l10n.mlStationFavorite,
                        child: Tap(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _sortBy(_Column.favorite),
                          child: PlatformGlyph(
                            Icons.favorite,
                            size: 11,
                            color: colors.normal,
                          ),
                        ),
                      ),
              ),
            ),
          ),
          Expanded(
            child: SkinList(
              skin: view.skin,
              colors: colors,
              controller: _rows,
              itemHeight: view.touch ? compactTarget : null,
              itemCount: stations.length,
              itemBuilder: (context, index) {
                final station = stations[index];
                return _StationRow(
                  key: ValueKey("station:${station.id}"),
                  station: station,
                  colors: colors,
                  picked: station.id == _picked,
                  touch: view.touch,
                  image: view.coverProvider,
                  favoriteLabel: station.favorite
                      ? widget.unfavoriteLabel
                      : widget.favoriteLabel,
                  onPick: () => _pick(station),
                  onPlay: () => widget.onPlay(station),
                  onMenu: () => _menu(host, station),
                  onFavorite: () => widget.onFavorite(station),
                );
              },
            ),
          ),
        ],
      );
    }
    return ColoredBox(
      color: colors.normalBg,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            SearchRow(
              controller: widget.search,
              focusNode: _searchFocus,
              colors: colors,
              label: widget.searchHint,
              clearLabel: l10n.mlTouchClearSearch,
              short: box.maxHeight < touchShortBelow,
              compact: view.sourcesOnTop,
              localizations: view.localizations,
              leading: LayoutButtons(
                colors: colors,
                localizations: view.localizations,
                kind: LayoutKind.stations,
                layout: settings.stationLayout,
                layouts: const [MusicLayout.tracks, MusicLayout.covers],
                coverSize: size,
                onCoverSize: covers
                    ? (size) => settings.setCoverSize("stations", size)
                    : null,
                onLayout: (layout) => host.update(() {
                  settings.stationLayout = layout;
                  settings.remember();
                }),
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.choices.isNotEmpty) ...[
                    SizedBox(
                      width: box.maxWidth < 420 ? 140 : 160,
                      child: _Choices(
                        choices: widget.choices,
                        colors: colors,
                        skin: view.skin,
                        touch: view.touch,
                      ),
                    ),
                    SizedBox(
                      width: 1,
                      child: ColoredBox(color: colors.normal.withAlpha(90)),
                    ),
                  ],
                  Expanded(
                    child: Focus(
                      focusNode: _focus,
                      onKeyEvent: (node, event) => _onKey(event),
                      child: content,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The text columns of a row or of the headings above them, with [favorite]
/// after them.
class _Cells extends StatelessWidget {
  const _Cells({
    required this.touch,
    required this.name,
    required this.genre,
    required this.quality,
    this.favorite,
    this.gestures,
  });

  final bool touch;
  final Widget name;
  final Widget genre;
  final Widget quality;

  /// The heart's column; none by touch, where a row's "⋯" is its one button.
  final Widget? favorite;

  /// Wraps the text columns alone: a double-click there must not make a press
  /// on [favorite] wait to see whether another follows.
  final Widget Function(Widget columns)? gestures;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Too narrow for all of them, the name and the heart stay.
      final wide = box.maxWidth >= 340;
      final columns = Row(
        children: [
          const SizedBox(width: 4),
          Expanded(flex: 3, child: name),
          if (wide) ...[
            const SizedBox(width: 6),
            Expanded(flex: 2, child: genre),
            const SizedBox(width: 6),
            SizedBox(width: 90, child: quality),
          ],
        ],
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: gestures?.call(columns) ?? columns),
          if (favorite case final favorite?)
            SizedBox(width: 26, child: favorite),
        ],
      );
    },
  );
}

class _Heading extends StatelessWidget {
  const _Heading(
    this.label, {
    required this.colors,
    required this.arrow,
    required this.onTap,
  });

  final String label;
  final PlEditConfig colors;

  /// Which way this column is sorted: ascending, descending, or not at all.
  final bool? arrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Text(
      "$label${arrow == null ? "" : (arrow! ? " ↑" : " ↓")}",
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: colors.normal, fontSize: 11),
    ),
  );
}

class _StationRow extends StatelessWidget {
  const _StationRow({
    super.key,
    required this.station,
    required this.colors,
    required this.picked,
    required this.touch,
    required this.image,
    required this.favoriteLabel,
    required this.onPick,
    required this.onPlay,
    required this.onMenu,
    required this.onFavorite,
  });

  final Station station;
  final PlEditConfig colors;
  final bool picked;
  final bool touch;
  final ImageProvider Function(String url) image;
  final String favoriteLabel;
  final VoidCallback onPick;
  final VoidCallback onPlay;
  final VoidCallback onMenu;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final color = picked ? colors.current : colors.normal;
    final style = TextStyle(
      color: color,
      fontSize: 12,
      fontFamily: colors.fontName.isEmpty ? null : colors.fontName,
    );
    final placeholder = PlatformGlyph(Icons.radio, size: 16, color: color);
    return Listener(
      // Picked as soon as it is pressed, not once a second click is ruled
      // out.
      onPointerDown: (_) => onPick(),
      child: ColoredBox(
        color: picked ? colors.selectedBg : const Color(0x00000000),
        child: _Cells(
          touch: touch,
          gestures: (columns) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: touch ? onPlay : null,
            onDoubleTap: touch ? null : onPlay,
            onSecondaryTap: onMenu,
            onLongPress: touch ? onMenu : null,
            child: columns,
          ),
          name: Row(
            children: [
              SizedBox.square(
                dimension: 16,
                child: station.image == null
                    ? placeholder
                    : Image(
                        image: image(station.image!),
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stack) => placeholder,
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Cell(station.name, style: style, fade: touch),
              ),
              if (touch && station.favorite)
                PlatformGlyph(
                  Icons.favorite,
                  size: 12,
                  color: color,
                  semanticLabel: LibraryBrowserLocalizations.of(
                    context,
                  ).mlStationFavorite,
                ),
              if (touch)
                RowMenuButton(
                  key: ValueKey("station-more:${station.id}"),
                  color: color,
                  onTap: onMenu,
                ),
            ],
          ),
          genre: _Cell(station.genre, style: style),
          quality: _Cell(station.quality, style: style),
          favorite: touch
              ? null
              : Semantics(
                  button: true,
                  label: favoriteLabel,
                  child: Tap(
                    key: ValueKey("station-favorite:${station.id}"),
                    behavior: HitTestBehavior.opaque,
                    onTap: onFavorite,
                    child: PlatformGlyph(
                      station.favorite ? Icons.favorite : Icons.favorite_border,
                      size: 14,
                      color: color,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {required this.style, this.fade = false});

  /// Fades a text too long for the cell, for one beside a row's "⋯".
  final bool fade;

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: fade ? TextOverflow.fade : TextOverflow.ellipsis,
    style: style,
  );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.choices,
    required this.colors,
    required this.skin,
    required this.touch,
  });

  final List<StationChoice> choices;
  final PlEditConfig colors;
  final ClassicSkinData? skin;
  final bool touch;

  @override
  Widget build(BuildContext context) => SkinList(
    skin: skin,
    colors: colors,
    itemHeight: touch ? compactTarget : null,
    itemCount: choices.length,
    itemBuilder: (context, index) {
      final choice = choices[index];
      if (choice.onTap == null) {
        return _ChoiceHeading(choice.label, colors: colors);
      }
      final color = choice.selected ? colors.current : colors.normal;
      return Tap(
        behavior: HitTestBehavior.opaque,
        onTap: choice.onTap!,
        child: ColoredBox(
          color: choice.selected ? colors.selectedBg : const Color(0x00000000),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _choicePadding),
            child: Row(
              children: [
                if (choice.icon case final icon?) ...[
                  PlatformGlyph(icon, size: 16, color: color),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    choice.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

const double _choicePadding = 10;

/// The name over a group of choices: a line above it and small type at the
/// foot of its row, so it doesn't read as one more thing to tap.
class _ChoiceHeading extends StatelessWidget {
  const _ChoiceHeading(this.label, {required this.colors});

  final String label;
  final PlEditConfig colors;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.normal.withAlpha(90))),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_choicePadding, 0, 4, 4),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.normal.withAlpha(180),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ),
    ),
  );
}
