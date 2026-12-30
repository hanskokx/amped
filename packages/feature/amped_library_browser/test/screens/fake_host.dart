import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_layouts.dart";
import "package:amped_library_browser/src/screens/library_view_panels.dart";
import "package:amped_library_browser/src/screens/library_view_picks.dart";
import "package:amped_library_browser/src/screens/library_view_tracks.dart";
import "package:amped_library_browser/src/screens/library_view_view_settings.dart";
import "package:amped_library_browser/src/widgets/cover_grid.dart";
import "package:flutter/widgets.dart";

/// A skin with only the playlist editor's picture, which is all the library's
/// colors need.
Future<ClassicSkinData> testSkin() async {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    Uint8List(280 * 186 * 4),
    280,
    186,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return ClassicSkinData(
    name: "test",
    images: {"pledit.bmp": await completer.future},
  );
}

/// The Media Library window as its bodies and layouts see it: real picks,
/// panels and view settings, and stand-ins for what the window draws for them
/// that show what they were asked for. Whatever else is asked of it throws,
/// so a widget that starts asking for more fails in its test.
class FakeHost implements LayoutHost {
  @override
  bool namesUnsettled = false;

  FakeHost(
    this.view, {
    this.rows = const [],
    this.sourcesOnTop = false,
    this.hasAlbumGrid = true,
  }) {
    picks = Picks(changed: (change) => change(), remember: () => remembered++);
    panels = Panels(changed: (change) => change());
    viewSettings = ViewSettings(
      changed: (change) => change(),
      remember: () => remembered++,
    );
  }

  @override
  final LibraryView view;

  /// What the statistics lists have.
  final List<PlayRow> rows;

  @override
  final bool sourcesOnTop;

  /// Whether the album grid is drawn: it is not for a source with no albums.
  final bool hasAlbumGrid;

  @override
  late final Picks picks;
  @override
  late final Panels panels;
  @override
  late final ViewSettings viewSettings;

  /// How many times something was handed over to be remembered.
  int remembered = 0;

  @override
  List<String> navPaths = const [];

  /// Draws what is shown again, as the window does after a change.
  void Function() redraw = () {};

  /// What the covers were laid out in: the panes, flex and headings.
  final List<({List<Widget?> panes, List<int>? flex, List<String>? labels})>
  columns = [];

  /// The ids of the cover grids asked for.
  final List<String> grids = [];

  /// What is typed in the search field.
  @override
  final TextEditingController query = TextEditingController();

  /// Set while the window asks "Press Esc again" during a scan.
  @override
  Timer? cancelPrompt;

  @override
  final GlobalKey<TrackTableState> musicTable = GlobalKey();

  @override
  Map<LibraryColumn, double> get widths => viewSettings.columnWidths;

  @override
  int ratingOf(TrackTags track) => track.rating ?? 0;

  /// What the window was asked to do, in order: `showTracks`, `nextPage`.
  final List<String> asked = [];

  /// The paths the context menu was opened for.
  final List<List<String>> menus = [];

  /// What the browser divider was dragged by, and the widest it could be.
  final List<({double dx, double widest})> drags = [];

  /// The pages and headings of what was shown a page at a time.
  final List<({List<Widget> pages, List<String> labels})> pagedViews = [];

  @override
  PlEditConfig get colors => view.colors;
  @override
  ClassicSkinData? get skin => view.skin;
  @override
  AppLocalizations get localizations => view.localizations;
  @override
  void artworkMenu(String key, List<String> paths, {bool grid = false}) =>
      menus.add(paths);
  @override
  String? panelKey(String panel) => null;
  @override
  VoidCallback? spaceMenu(String key, {bool grid = false}) => null;

  @override
  void showTracks() => asked.add("showTracks");
  @override
  void nextBrowsePage() => asked.add("nextPage");

  @override
  List<CoverItem> coverItems(
    List<TrackTags> all,
    List<String> paths, {
    required bool books,
    required bool podcasts,
    required bool movies,
    required bool shows,
  }) => const [];

  @override
  void update(VoidCallback change) {
    change();
    redraw();
  }

  @override
  List<PlayRow> statRows(PlayList list) => rows;

  @override
  Widget? get playlistsPanel => null;

  @override
  RemoteSourceType? sourceTypeOf(String location) => null;

  @override
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) {}

  @override
  String pickedOr(Set<String> picked, String all) =>
      picked.isEmpty ? all : picked.join(", ");

  @override
  Widget paged(
    PlEditConfig colors,
    List<Widget> pages,
    List<String> labels, {
    List<String?>? badges,
  }) {
    pagedViews.add((pages: pages, labels: labels));
    return Column(children: pages);
  }

  @override
  Widget coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  }) {
    columns.add((panes: all, flex: flex, labels: labels));
    return Column(children: [for (final pane in all) ?pane]);
  }

  @override
  Widget coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id = "covers",
    double tileWidth = CoverGrid.defaultTileWidth,
  }) {
    grids.add(id);
    return Text("grid $id");
  }

  @override
  Widget? albumGrid(
    PlEditConfig colors, {
    required List<TrackTags> all,
    required bool shows,
    required String id,
    required double size,
  }) => hasAlbumGrid ? coverGrid(const [], colors, id: id) : null;

  @override
  List<CoverItem> artistTiles(List<TrackTags> all, {required bool shows}) =>
      const [];

  @override
  List<CoverItem> episodeTiles(List<TrackTags> tracks, List<String> paths) =>
      const [];

  @override
  double coverSize(String kind, double fallback) => fallback;

  @override
  void dragBrowser(double dx, double widest) =>
      drags.add((dx: dx, widest: widest));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError("The widget asked the host for $invocation");
}
