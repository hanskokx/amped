import "dart:async";
import "dart:math" as math;

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../api/archive_skin_library.dart";
import "../api/skin_archive_api.dart";
import "../bloc/skin_browser_bloc.dart";
import "../generated/skins_localizations.dart";
import "../services/skin_manager.dart";
import "skin_load_failed.dart";

/// The Online page of the Preferences dialog, under Skins.
const PreferencesPage skinsOnlinePreferences = PreferencesPage("skinsOnline");

const double _kTileHeight = 210;
const double _tileSpacing = 8;
const double _kTileMaxWidth = 220;
const double _gridPadding = 12;

/// On a phone the tiles are smaller, three across, so a screen shows many
/// skins at once; a tap opens the large preview.
const double _handheldTileHeight = 196;
const double _handheldTileMaxWidth = 150;

/// The online skin browser: a searchable, sortable grid of the Internet
/// Archive's classic and modern skins and gnome-look.org's Audacious skins,
/// which a filter can narrow to one kind. Hovering a skin dims it under Preview and
/// Download buttons; clicking it opens a preview that the arrow keys step
/// through.
///
/// On a phone or tablet ([handheld]) the download buttons always show, a
/// swipe steps through the preview, and only classic skins are listed, so there
/// is no filter.
class SkinBrowserPage extends StatefulWidget {
  const SkinBrowserPage({
    required this.library,
    required this.install,
    this.onReportSkin,
    this.handheld = false,
    super.key,
  });

  final ArchiveSkinLibrary library;
  final SkinInstallFn install;

  /// Opens a bug report about a skin: offered in its preview, and when it is
  /// downloaded and does not load.
  final void Function(String name, Uri link)? onReportSkin;
  final bool handheld;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({
    required ArchiveSkinLibrary library,
    required SkinInstallFn install,
    void Function(String name, Uri link)? onReportSkin,
  }) => PreferencesPageSpec(
    page: skinsOnlinePreferences,
    title: (localizations) => localizations.skinsOnline,
    icon: Icons.cloud_download_outlined,
    builder: (context, {required active}) => PreferencesColumn(
      child: SkinBrowserPage(
        library: library,
        install: install,
        onReportSkin: onReportSkin,
      ),
    ),
  );

  @override
  State<SkinBrowserPage> createState() => _SkinBrowserPageState();
}

class _SkinBrowserPageState extends State<SkinBrowserPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final SkinBrowserBloc _model = SkinBrowserBloc(
    api: SkinArchiveApi(widget.library),
    install: widget.install,
    classicOnly: widget.handheld,
  );
  StreamSubscription<SkinBrowserState>? _changes;
  double _gridWidth = 0;
  Timer? _debounce;

  /// How long typing must pause before the search runs.
  static const _searchDelay = Duration(milliseconds: 400);

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () => unawaited(_runSearch(text)));
  }

  Future<void> _runSearch(String text) async {
    _debounce?.cancel();
    // Typing and settling back on the same text is not a new search.
    if (text.trim() == _model.state.query) return;
    final done = _model.stream.firstWhere((s) => !s.loading);
    _model.add(SkinBrowserSearched(text));
    await done;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _runSort(SkinSort sort) async {
    if (sort != _model.state.sort) {
      final done = _model.stream.firstWhere((s) => !s.loading);
      _model.add(SkinBrowserSorted(sort));
      await done;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _runFilter(SkinKind kind) async {
    if (kind != _model.state.kind) {
      final done = _model.stream.firstWhere((s) => !s.loading);
      _model.add(SkinBrowserFiltered(kind));
      await done;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  static String _kindLabel(SkinsLocalizations text, SkinKind kind) =>
      switch (kind) {
        SkinKind.all => text.skinKindAll,
        SkinKind.classic => text.skinKindClassic,
        SkinKind.modern => text.skinKindModern,
        SkinKind.audacious => text.skinKindAudacious,
      };

  static String _sortLabel(SkinsLocalizations text, SkinSort sort) =>
      switch (sort) {
        SkinSort.popular => text.skinSortPopular,
        SkinSort.newest => text.skinSortNewest,
        SkinSort.random => text.skinSortRandom,
      };

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadNearEnd);
    _changes = _model.stream.listen((_) {
      _reportLoadFailures();
      _loadNearEnd();
    });
    _model.add(const SkinBrowserLoaded(reset: true));
  }

  /// The failures already told of.
  final _reported = Set<AppError>.identity();

  /// Says so when a downloaded skin could not be put on: a tile's button has
  /// only a tooltip, which is easy to miss.
  void _reportLoadFailures() {
    for (final MapEntry(key: id, value: failure)
        in _model.state.failed.entries) {
      if (failure.cause case SkinLoadException(:final name)
          when _reported.add(failure)) {
        final link = _model.state.skins
            .where((skin) => skin.id == id)
            .firstOrNull
            ?.pageUrl;
        final report = widget.onReportSkin;
        unawaited(
          showSkinLoadFailed(
            context,
            name,
            onReportBug: report == null || link == null
                ? null
                : () => report(name, link),
          ),
        );
      }
    }
  }

  /// Loads the next page once the scroll is within a couple of screens of
  /// the end, or the loaded skins don't fill the view yet.
  void _loadNearEnd() {
    if (!_model.state.hasMore ||
        _model.state.loading ||
        _model.state.error != null)
      return;
    if (!_scroll.hasClients) {
      // The grid isn't built yet; look again after it lays out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadNearEnd();
      });
      return;
    }
    final position = _scroll.position;
    if (position.extentAfter < position.viewportDimension) {
      _model.add(const SkinBrowserLoaded(reset: false));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    unawaited(_changes?.cancel());
    _search.dispose();
    _scroll.dispose();
    unawaited(_model.close());
    super.dispose();
  }

  /// How many tiles fit in a row, as the grid lays them out.
  int get _columns => math.max(
    1,
    ((_gridWidth + _tileSpacing) / (_tileMaxWidth + _tileSpacing)).ceil(),
  );

  double get _tileMaxWidth =>
      widget.handheld ? _handheldTileMaxWidth : _kTileMaxWidth;
  double get _tileHeight =>
      widget.handheld ? _handheldTileHeight : _kTileHeight;

  /// Scrolls the minimum needed to bring the tile at [index] fully in view.
  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final top = (index ~/ _columns) * (_tileHeight + _tileSpacing);
    final bottom = top + _tileHeight;
    final position = _scroll.position;
    final double? target;
    if (top < position.pixels) {
      target = top;
    } else if (bottom > position.pixels + position.viewportDimension) {
      target = bottom - position.viewportDimension;
    } else {
      target = null;
    }
    if (target == null) return;
    unawaited(
      _scroll.animateTo(
        target.clamp(0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
      ),
    );
  }

  Future<void> _openPreview(int index) async {
    final preview = _PreviewPosition(index);
    await showPlatformDialog<void>(
      context: context,
      builder: (context) => _SkinPreview(
        model: _model,
        position: preview,
        swipe: widget.handheld,
        fullScreen: widget.handheld,
        onReportSkin: widget.onReportSkin,
      ),
    );
    if (!mounted) return;
    // The preview may have moved to a skin that is not on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reveal(preview.index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SkinsLocalizations.delegate],
      child: Builder(
        builder: (context) {
          if (widget.handheld) {
            final localizations = SkinsLocalizations.of(context);
            final scheme = Theme.of(context).colorScheme;
            return BlocBuilder<SkinBrowserBloc, SkinBrowserState>(
              bloc: _model,
              builder: (context, _) {
                final error = _model.state.error;
                final empty =
                    _model.state.skins.isEmpty &&
                    !_model.state.loading &&
                    !_model.state.hasMore &&
                    error == null;
                return Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: empty
                                ? Center(
                                    child: Text(
                                      localizations.skinBrowserNoResults,
                                    ),
                                  )
                                : LayoutBuilder(
                                    builder: (context, constraints) {
                                      _gridWidth =
                                          constraints.maxWidth -
                                          2 * _gridPadding;
                                      return PlatformRefreshIndicator(
                                        onRefresh: () =>
                                            _model.loadPage(reset: true),
                                        child: CustomScrollView(
                                          controller: _scroll,
                                          // Short lists can still be pulled down to reload.
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          slivers: [
                                            SliverPadding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    _gridPadding,
                                                    _gridPadding,
                                                    _gridPadding,
                                                    0,
                                                  ),
                                              sliver: SliverGrid(
                                                gridDelegate:
                                                    SliverGridDelegateWithMaxCrossAxisExtent(
                                                      maxCrossAxisExtent:
                                                          _tileMaxWidth,
                                                      mainAxisExtent:
                                                          _tileHeight,
                                                      mainAxisSpacing:
                                                          _tileSpacing,
                                                      crossAxisSpacing:
                                                          _tileSpacing,
                                                    ),
                                                delegate:
                                                    SliverChildBuilderDelegate(
                                                      childCount: _model
                                                          .state
                                                          .skins
                                                          .length,
                                                      (context, index) =>
                                                          _SkinTile(
                                                            key: ValueKey(
                                                              _model
                                                                  .state
                                                                  .skins[index]
                                                                  .id,
                                                            ),
                                                            model: _model,
                                                            skin: _model
                                                                .state
                                                                .skins[index],
                                                            onOpen: () =>
                                                                unawaited(
                                                                  _openPreview(
                                                                    index,
                                                                  ),
                                                                ),
                                                            handheld: true,
                                                          ),
                                                    ),
                                              ),
                                            ),
                                            // Room under the last row for the floating bar.
                                            const SliverToBoxAdapter(
                                              child: SizedBox(height: 88),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                          if (_model.state.loading)
                            const Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: PlatformProgressBar(minHeight: 2),
                            ),
                          Positioned(
                            left: _gridPadding,
                            right: _gridPadding,
                            bottom: _gridPadding,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (error != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: PlatformMaterial(
                                      color: scheme.errorContainer,
                                      borderRadius: BorderRadius.circular(16),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          4,
                                          8,
                                          4,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _model.state.offline
                                                    ? localizations
                                                          .skinBrowserOffline
                                                    : localizations
                                                          .skinBrowserUnreachable,
                                                style: TextStyle(
                                                  color:
                                                      scheme.onErrorContainer,
                                                ),
                                              ),
                                            ),
                                            PlatformTextButton(
                                              onPressed: () => _model.add(
                                                SkinBrowserLoaded(
                                                  reset: _model
                                                      .state
                                                      .skins
                                                      .isEmpty,
                                                ),
                                              ),
                                              child: Text(
                                                localizations.skinBrowserRetry,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                _FloatingSearchBar(
                                  search: _search,
                                  sort: _model.state.sort,
                                  onChanged: _onSearchChanged,
                                  onSubmitted: (text) =>
                                      unawaited(_runSearch(text)),
                                  onSort: (sort) => unawaited(_runSort(sort)),
                                  sortLabel: (sort) =>
                                      _sortLabel(localizations, sort),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Fixed under the bar, not part of the scrolling list.
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: _gridPadding,
                        vertical: 8,
                      ),
                      child: _Credit(sources: [SkinKind.classic]),
                    ),
                  ],
                );
              },
            );
          }
          final localizations = AppLocalizations.of(context);
          final l10n = SkinsLocalizations.of(context);
          return BlocBuilder<SkinBrowserBloc, SkinBrowserState>(
            bloc: _model,
            builder: (context, _) {
              final error = _model.state.error;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(_gridPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PreferencesPageHeader(
                          icon: Icons.cloud_download_outlined,
                          text: localizations.skinsOnline,
                          hint: l10n.skinsOnlineHint,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: PlatformTextField(
                                controller: _search,
                                decoration: InputDecoration(
                                  prefixIcon: const PlatformGlyph(Icons.search),
                                  hintText: l10n.skinBrowserSearchHint,
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                                onChanged: _onSearchChanged,
                                onSubmitted: (text) =>
                                    unawaited(_runSearch(text)),
                              ),
                            ),
                            if (_model.state.available.length > 1)
                              PlatformMenuButton<SkinKind>(
                                tooltip: l10n.skinBrowserFilter,
                                icon: Icons.filter_list,
                                values: [
                                  SkinKind.all,
                                  ..._model.state.available,
                                ],
                                label: (kind) => _kindLabel(l10n, kind),
                                selected: _model.state.kind,
                                onSelected: (kind) =>
                                    unawaited(_runFilter(kind)),
                              ),
                            PlatformMenuButton<SkinSort>(
                              tooltip: l10n.skinBrowserSort,
                              icon: Icons.sort,
                              values: SkinSort.values,
                              label: (sort) => _sortLabel(l10n, sort),
                              selected: _model.state.sort,
                              onSelected: (sort) => unawaited(_runSort(sort)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _gridPadding,
                      ),
                      child: PlatformCard(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child:
                            _model.state.skins.isEmpty &&
                                !_model.state.loading &&
                                !_model.state.hasMore &&
                                error == null
                            ? Center(child: Text(l10n.skinBrowserNoResults))
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  _gridWidth =
                                      constraints.maxWidth - 2 * _gridPadding;
                                  final grid = GridView.builder(
                                    controller: _scroll,
                                    padding: const EdgeInsets.all(_gridPadding),
                                    gridDelegate:
                                        SliverGridDelegateWithMaxCrossAxisExtent(
                                          maxCrossAxisExtent: _tileMaxWidth,
                                          mainAxisExtent: _tileHeight,
                                          mainAxisSpacing: _tileSpacing,
                                          crossAxisSpacing: _tileSpacing,
                                        ),
                                    itemCount: _model.state.skins.length,
                                    itemBuilder: (context, index) => _SkinTile(
                                      key: ValueKey(
                                        _model.state.skins[index].id,
                                      ),
                                      model: _model,
                                      skin: _model.state.skins[index],
                                      onOpen: () =>
                                          unawaited(_openPreview(index)),
                                      handheld: false,
                                    ),
                                  );
                                  return grid;
                                },
                              ),
                      ),
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _model.state.offline
                                  ? l10n.skinBrowserOffline
                                  : l10n.skinBrowserUnreachable,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                          PlatformTextButton(
                            onPressed: () => _model.add(
                              SkinBrowserLoaded(
                                reset: _model.state.skins.isEmpty,
                              ),
                            ),
                            child: Text(l10n.skinBrowserRetry),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Credit(sources: _model.state.available),
                        ),
                        if (_model.state.loading)
                          const SizedBox.square(
                            dimension: 18,
                            child: PlatformProgressRing(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// The floating controls of the phone browser: a search bar, and beside it
/// a separate button that picks the sort order. Both take the platform's
/// look.
class _FloatingSearchBar extends StatelessWidget {
  const _FloatingSearchBar({
    required this.search,
    required this.sort,
    required this.onChanged,
    required this.onSubmitted,
    required this.onSort,
    required this.sortLabel,
  });

  final TextEditingController search;
  final SkinSort sort;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<SkinSort> onSort;
  final String Function(SkinSort) sortLabel;

  @override
  Widget build(BuildContext context) {
    final localizations = SkinsLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: PlatformSearchBar(
            controller: search,
            hintText: localizations.skinBrowserSearchHint,
            clearTooltip: localizations.skinBrowserClear,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
          ),
        ),
        const SizedBox(width: 12),
        PlatformMenuButton<SkinSort>(
          tooltip: localizations.skinBrowserSort,
          icon: Icons.sort,
          values: SkinSort.values,
          label: sortLabel,
          selected: sort,
          onSelected: onSort,
          trigger: (context, open) => PlatformFloatingButton(
            tooltip: localizations.skinBrowserSort,
            onPressed: open,
            icon: Icons.sort,
          ),
        ),
      ],
    );
  }
}

/// Where the skins come from, with each site's name as a link that opens its
/// page in the browser. Only the sites that answer are named.
class _Credit extends StatefulWidget {
  const _Credit({required this.sources});

  /// The kinds listed.
  final List<SkinKind> sources;

  @override
  State<_Credit> createState() => _CreditState();
}

class _CreditState extends State<_Credit> {
  final _archive = TapGestureRecognizer();
  final _gnomeLook = TapGestureRecognizer();

  static void _open(Uri url) =>
      unawaited(launchUrl(url, mode: LaunchMode.externalApplication));

  @override
  void initState() {
    super.initState();
    _archive.onTap = () => _open(
      widget.sources.contains(SkinKind.classic)
          ? ArchiveSkinLibrary.collectionUrl
          : ArchiveSkinLibrary.modernCollectionUrl,
    );
    _gnomeLook.onTap = () => _open(ArchiveSkinLibrary.gnomeLookUrl);
  }

  @override
  void dispose() {
    _archive.dispose();
    _gnomeLook.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = SkinsLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    final linkStyle = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      decoration: TextDecoration.underline,
    );
    final archive =
        widget.sources.contains(SkinKind.classic) ||
        widget.sources.contains(SkinKind.modern);
    final gnomeLook = widget.sources.contains(SkinKind.audacious);
    if (!archive && !gnomeLook) return const SizedBox.shrink();
    final text = archive && gnomeLook
        ? localizations.skinBrowserCreditDesktop
        : archive
        ? localizations.skinBrowserCredit
        : localizations.skinBrowserCreditGnome;
    final links = {
      if (archive) localizations.skinBrowserCreditLink: _archive,
      if (gnomeLook) localizations.skinBrowserCreditGnomeLink: _gnomeLook,
    };
    // A translation that leaves a link out reads as plain text there.
    final spans = <TextSpan>[];
    text.splitMapJoin(
      RegExp(links.keys.map(RegExp.escape).join("|")),
      onMatch: (match) {
        spans.add(
          TextSpan(
            text: match[0],
            recognizer: links[match[0]],
            style: linkStyle,
          ),
        );
        return "";
      },
      onNonMatch: (plain) {
        spans.add(TextSpan(text: plain));
        return "";
      },
    );
    return Row(
      children: [
        PlatformGlyph(Icons.info_outline, size: 16, color: style?.color),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(TextSpan(style: style, children: spans)),
        ),
      ],
    );
  }
}

/// Where the preview currently is in the browser's list, shared with the
/// page so it can scroll there once the preview closes.
class _PreviewPosition {
  _PreviewPosition(this.index);

  int index;
}

/// A skin's preview image, or a placeholder while it loads or when it fails.
class _SkinImage extends StatelessWidget {
  const _SkinImage({
    required this.model,
    required this.skin,
  });

  final SkinBrowserBloc model;
  final ArchiveSkin skin;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: model.screenshot(skin),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
            errorBuilder: (context, _, _) =>
                const PlatformGlyph(Icons.broken_image_outlined),
          );
        }
        if (snapshot.hasError)
          return const PlatformGlyph(Icons.broken_image_outlined);
        return const _Loading();
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox.square(
      dimension: 18,
      child: PlatformProgressRing(strokeWidth: 2),
    ),
  );
}

/// The download button of a skin: a spinner while downloading, a check once
/// installed, a retry icon after a failure.
class _DownloadButton extends StatelessWidget {
  const _DownloadButton({
    required this.model,
    required this.skin,
    this.compact = false,
    this.labeled = false,
  });

  final SkinBrowserBloc model;
  final ArchiveSkin skin;

  /// Smaller, to sit in the footer of a tile.
  final bool compact;

  /// A button with words beside the icon, for the large preview.
  final bool labeled;

  @override
  Widget build(BuildContext context) {
    final localizations = SkinsLocalizations.of(context);
    return BlocBuilder<SkinBrowserBloc, SkinBrowserState>(
      bloc: model,
      builder: (context, _) {
        if (model.state.installing.contains(skin.id)) {
          if (labeled) {
            return PlatformFilledButton.tonalIcon(
              onPressed: null,
              icon: const SizedBox.square(
                dimension: 18,
                child: PlatformProgressRing(strokeWidth: 2),
              ),
              label: Text(localizations.skinBrowserDownloading),
            );
          }
          return const Padding(
            padding: EdgeInsets.all(10),
            child: SizedBox.square(
              dimension: 16,
              child: PlatformProgressRing(strokeWidth: 2),
            ),
          );
        }
        final failure = model.state.failed[skin.id];
        final installed = model.state.installed.contains(skin.id);
        if (labeled) {
          return PlatformFilledButton.icon(
            onPressed: installed
                ? null
                : () => model.add(SkinBrowserDownloaded(skin)),
            icon: PlatformGlyph(
              failure != null
                  ? Icons.refresh
                  : installed
                  ? Icons.check
                  : Icons.download,
            ),
            label: Text(
              failure != null
                  ? localizations.skinBrowserRetry
                  : installed
                  ? localizations.skinBrowserInstalled
                  : localizations.skinBrowserUse,
            ),
          );
        }
        return PlatformIconButton.filledTonal(
          style: compact
              ? IconButton.styleFrom(
                  minimumSize: const Size.square(32),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : null,
          iconSize: compact ? 18 : null,
          tooltip: failure?.cause is SkinLoadException
              ? AppLocalizations.of(
                  context,
                ).skinLoadFailed((failure!.cause! as SkinLoadException).name)
              : failure != null
              ? localizations.skinBrowserError("$failure")
              : installed
              ? localizations.skinBrowserInstalled
              : localizations.skinBrowserInstall,
          icon: PlatformGlyph(
            failure != null
                ? Icons.refresh
                : installed
                ? Icons.check
                : Icons.download,
          ),
          onPressed: installed
              ? null
              : () => model.add(SkinBrowserDownloaded(skin)),
        );
      },
    );
  }
}

class _SkinTile extends StatefulWidget {
  const _SkinTile({
    required this.model,
    required this.skin,
    required this.onOpen,
    required this.handheld,
    super.key,
  });

  final SkinBrowserBloc model;
  final ArchiveSkin skin;
  final VoidCallback onOpen;

  /// Without a pointer there is no hover to show the download button on, so
  /// it sits in the tile's footer, clear of the preview.
  final bool handheld;

  @override
  State<_SkinTile> createState() => _SkinTileState();
}

class _SkinTileState extends State<_SkinTile> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final skin = widget.skin;
    final localizations = SkinsLocalizations.of(context);
    final active = !widget.handheld && (_hovered || _focused);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      // Reaching the tile with the keyboard shows the same actions.
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) => setState(() => _focused = value),
        child: PlatformCard(
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: PlatformInkWell(
                  onTap: widget.onOpen,
                  // A magnifier: clicking opens the larger preview.
                  mouseCursor: SystemMouseCursors.zoomIn,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _SkinImage(model: model, skin: skin),
                            if (active) ...[
                              // Dims the picture, and leaves its name clear.
                              ColoredBox(
                                color: Colors.black.withValues(alpha: 0.45),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: 12,
                                children: [
                                  PlatformIconButton.filledTonal(
                                    tooltip: localizations.skinBrowserPreview,
                                    icon: const PlatformGlyph(
                                      Icons.visibility_outlined,
                                    ),
                                    onPressed: widget.onOpen,
                                  ),
                                  _DownloadButton(model: model, skin: skin),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (widget.handheld)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  skin.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              _DownloadButton(
                                model: model,
                                skin: skin,
                                compact: true,
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            skin.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // A skin that is busy, done or failed says so in its corner while
              // the actions are away.
              if (!widget.handheld)
                BlocBuilder<SkinBrowserBloc, SkinBrowserState>(
                  bloc: model,
                  builder: (context, _) {
                    final stateful =
                        model.state.installing.contains(skin.id) ||
                        model.state.installed.contains(skin.id) ||
                        model.state.failed.containsKey(skin.id);
                    return Positioned(
                      top: 2,
                      right: 2,
                      child: Visibility(
                        visible: stateful && !active,
                        child: _DownloadButton(model: model, skin: skin),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The large preview of a skin. Left/Right (keys or buttons) step through
/// the browser's skins, loading more when it runs off the end; Escape closes.
class _SkinPreview extends StatefulWidget {
  const _SkinPreview({
    required this.model,
    required this.position,
    required this.swipe,
    required this.fullScreen,
    this.onReportSkin,
  });

  final SkinBrowserBloc model;
  final _PreviewPosition position;

  /// Whether a sideways swipe steps through the skins.
  final bool swipe;

  /// Whether tapping the picture opens it full screen.
  final bool fullScreen;

  final void Function(String name, Uri link)? onReportSkin;

  @override
  State<_SkinPreview> createState() => _SkinPreviewState();
}

class _SkinPreviewState extends State<_SkinPreview> {
  int get _index => widget.position.index;

  bool _canStep(int delta) {
    final next = _index + delta;
    if (next < 0) return false;
    return next < widget.model.state.skins.length || widget.model.state.hasMore;
  }

  Future<void> _step(int delta) async {
    final model = widget.model;
    final next = _index + delta;
    if (next < 0) return;
    if (next >= model.state.skins.length) {
      if (!model.state.hasMore) return;
      await model.loadPage(reset: false);
      if (!mounted || next >= model.state.skins.length) return;
    }
    setState(() => widget.position.index = next);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      unawaited(_step(-1));
    } else if (key == LogicalKeyboardKey.arrowRight) {
      unawaited(_step(1));
    } else if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SkinsLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = SkinsLocalizations.of(context);
          final model = widget.model;
          return BlocBuilder<SkinBrowserBloc, SkinBrowserState>(
            bloc: model,
            builder: (context, _) {
              final skin = model
                  .state
                  .skins[math.min(_index, model.state.skins.length - 1)];
              return Focus(
                autofocus: true,
                onKeyEvent: _onKey,
                child: PlatformDialog(
                  insetPadding: const EdgeInsets.all(16),
                  child: GestureDetector(
                    // The space around a small picture swipes too.
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragEnd: widget.swipe
                        ? (details) {
                            final speed = details.primaryVelocity ?? 0;
                            if (speed != 0)
                              unawaited(_step(speed < 0 ? 1 : -1));
                          }
                        : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 640,
                        maxHeight: 480,
                      ),
                      child: Row(
                        children: [
                          PlatformIconButton(
                            tooltip: localizations.skinBrowserPrevious,
                            icon: const PlatformGlyph(Icons.chevron_left),
                            onPressed: _canStep(-1)
                                ? () => unawaited(_step(-1))
                                : null,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    skin.title,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: widget.fullScreen
                                          ? () => unawaited(
                                              Navigator.of(context).push<void>(
                                                platformPageRoute<void>(
                                                  context: context,
                                                  fullscreenDialog: true,
                                                  builder: (_) =>
                                                      _FullScreenSkin(
                                                        model: model,
                                                        skin: skin,
                                                      ),
                                                ),
                                              ),
                                            )
                                          : null,
                                      child: _SkinImage(
                                        model: model,
                                        skin: skin,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Center(
                                    child: Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      children: [
                                        _DownloadButton(
                                          model: model,
                                          skin: skin,
                                          labeled: true,
                                        ),
                                        if (widget.onReportSkin
                                            case final report?)
                                          PlatformTextButton(
                                            onPressed: () {
                                              Navigator.of(context).pop();
                                              report(skin.title, skin.pageUrl);
                                            },
                                            child: Text(
                                              localizations.skinReportBroken,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PlatformIconButton(
                            tooltip: localizations.skinBrowserNext,
                            icon: const PlatformGlyph(Icons.chevron_right),
                            onPressed: _canStep(1)
                                ? () => unawaited(_step(1))
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// A skin's picture filling the screen, which can be pinched to zoom.
class _FullScreenSkin extends StatelessWidget {
  const _FullScreenSkin({required this.model, required this.skin});

  final SkinBrowserBloc model;
  final ArchiveSkin skin;

  @override
  Widget build(BuildContext context) {
    return PlatformScaffold(
      // The picture runs under the bar, so it fills the whole window.
      extendBodyBehindAppBar: true,
      appBar: PlatformAppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(skin.title),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          maxScale: 6,
          child: SizedBox.expand(
            child: _SkinImage(model: model, skin: skin),
          ),
        ),
      ),
    );
  }
}
