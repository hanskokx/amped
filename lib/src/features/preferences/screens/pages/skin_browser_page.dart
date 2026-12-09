import "dart:async";
import "dart:math" as math;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../../../../skin/archive_skin_library.dart";

/// Installs the downloaded skin archive and makes it the active skin.
typedef SkinInstallFn = Future<SkinInfo> Function(
  Uint8List bytes, {
  String? name,
  String? fileName,
});

/// What the skin browser shows and does: the skins fetched so far, the
/// search, and which skins are downloading, installed or failed.
class _SkinBrowserModel extends ChangeNotifier {
  _SkinBrowserModel(this.library, this.install, {required this.classicOnly});

  final ArchiveSkinLibrary library;
  final SkinInstallFn install;

  /// Whether modern skins are left out.
  final bool classicOnly;

  final List<ArchiveSkin> skins = [];
  final Set<String> installed = {};
  final Set<String> installing = {};
  final Map<String, Object> failed = {};
  final Map<String, Future<Uint8List>> _shots = {};
  int total = 0;

  /// Where the next page starts in the library's listing, which can hold
  /// more than [skins] does.
  int _next = 0;
  bool loading = false;
  Object? error;
  String query = "";
  SkinSort sort = SkinSort.popular;

  /// Bumped per new search so a slow, superseded reply is dropped.
  int _generation = 0;
  bool _disposed = false;

  bool get hasMore => _next < total;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<Uint8List> screenshot(ArchiveSkin skin) =>
      _shots.putIfAbsent(skin.id, () => library.screenshot(skin));

  Future<void> search(String text) {
    query = text.trim();
    return load(reset: true);
  }

  Future<void> setSort(SkinSort value) {
    if (value == sort) return Future.value();
    sort = value;
    return load(reset: true);
  }

  Future<void> load({required bool reset}) async {
    if (loading && !reset) return;
    if (reset) {
      _generation++;
      skins.clear();
      total = 0;
      _next = 0;
    }
    final generation = _generation;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final from = _next;
      final page = await library.browse(query: query, sort: sort, offset: from);
      if (generation != _generation) return;
      // A shuffled listing can repeat a skin from an earlier page.
      final seen = {for (final skin in skins) skin.id};
      skins.addAll([
        for (final skin in page.skins)
          if ((!classicOnly || !skin.modern) && seen.add(skin.id)) skin,
      ]);
      _next = page.next ?? from + page.skins.length;
      // A page that gets no further is the last, whatever the count says.
      total = _next > from ? page.total : _next;
      loading = false;
    } on Object catch (e) {
      if (generation != _generation) return;
      error = e;
      loading = false;
    }
    notifyListeners();
  }

  Future<void> download(ArchiveSkin skin) async {
    if (installing.contains(skin.id)) return;
    installing.add(skin.id);
    failed.remove(skin.id);
    notifyListeners();
    try {
      final bytes = await library.download(skin);
      await install(bytes, name: skin.title, fileName: skin.installFileName);
      installed.add(skin.id);
    } on Object catch (e) {
      failed[skin.id] = e;
    }
    installing.remove(skin.id);
    notifyListeners();
  }
}

const double _kTileHeight = 210;
const double _tileSpacing = 8;
const double _kTileMaxWidth = 220;
const double _gridPadding = 12;

/// On a phone the tiles are smaller, three across, so a screen shows many
/// skins at once; a tap opens the large preview.
const double _handheldTileHeight = 196;
const double _handheldTileMaxWidth = 150;

/// The online skin browser: a searchable, sortable grid of the Internet
/// Archive's skin collection. Hovering a skin shows a download button; clicking it opens a
/// preview that the arrow keys step through.
///
/// On a phone or tablet ([handheld]) the download buttons always show, a
/// swipe steps through the preview, and modern skins are left out.
class SkinBrowserPage extends StatefulWidget {
  const SkinBrowserPage({
    required this.library,
    required this.install,
    this.handheld = false,
    super.key,
  });

  final ArchiveSkinLibrary library;
  final SkinInstallFn install;
  final bool handheld;

  @override
  State<SkinBrowserPage> createState() => _SkinBrowserPageState();
}

class _SkinBrowserPageState extends State<SkinBrowserPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final _SkinBrowserModel _model = _SkinBrowserModel(
    widget.library,
    widget.install,
    classicOnly: widget.handheld,
  );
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
    if (text.trim() == _model.query) return;
    await _model.search(text);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _runSort(SkinSort sort) async {
    await _model.setSort(sort);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  static String _sortLabel(AppLocalizations text, SkinSort sort) =>
      switch (sort) {
        SkinSort.popular => text.skinSortPopular,
        SkinSort.newest => text.skinSortNewest,
        SkinSort.random => text.skinSortRandom,
      };

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadNearEnd);
    _model.addListener(_loadNearEnd);
    unawaited(_model.load(reset: true));
  }

  /// Loads the next page once the scroll is within a couple of screens of
  /// the end, or the loaded skins don't fill the view yet.
  void _loadNearEnd() {
    if (!_model.hasMore || _model.loading || _model.error != null) return;
    if (!_scroll.hasClients) {
      // The grid isn't built yet; look again after it lays out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadNearEnd();
      });
      return;
    }
    final position = _scroll.position;
    if (position.extentAfter < position.viewportDimension) {
      unawaited(_model.load(reset: false));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _model.removeListener(_loadNearEnd);
    _search.dispose();
    _scroll.dispose();
    _model.dispose();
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
    await showDialog<void>(
      context: context,
      builder: (context) => _SkinPreview(
        model: _model,
        position: preview,
        swipe: widget.handheld,
        fullScreen: widget.handheld,
      ),
    );
    if (!mounted) return;
    // The preview may have moved to a skin that is not on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reveal(preview.index);
    });
  }

  /// The phone layout: the skins fill the screen, under a floating search
  /// bar with the sort button joined to it, as one piece of glass.
  Widget _buildHandheld(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final error = _model.error;
        final empty =
            _model.skins.isEmpty &&
            !_model.loading &&
            !_model.hasMore &&
            error == null;
        return Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: empty
                        ? Center(
                            child: Text(localizations.skinBrowserNoResults),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              _gridWidth =
                                  constraints.maxWidth - 2 * _gridPadding;
                              return RefreshIndicator(
                                onRefresh: () => _model.load(reset: true),
                                child: CustomScrollView(
                                  controller: _scroll,
                                  // Short lists can still be pulled down to reload.
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  slivers: [
                                    SliverPadding(
                                      padding: const EdgeInsets.fromLTRB(
                                        _gridPadding,
                                        _gridPadding,
                                        _gridPadding,
                                        0,
                                      ),
                                      sliver: SliverGrid(
                                        gridDelegate:
                                            SliverGridDelegateWithMaxCrossAxisExtent(
                                              maxCrossAxisExtent: _tileMaxWidth,
                                              mainAxisExtent: _tileHeight,
                                              mainAxisSpacing: _tileSpacing,
                                              crossAxisSpacing: _tileSpacing,
                                            ),
                                        delegate: SliverChildBuilderDelegate(
                                          childCount: _model.skins.length,
                                          (context, index) => _SkinTile(
                                            key: ValueKey(
                                              _model.skins[index].id,
                                            ),
                                            model: _model,
                                            skin: _model.skins[index],
                                            onOpen: () =>
                                                unawaited(_openPreview(index)),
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
                  if (_model.loading)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: LinearProgressIndicator(minHeight: 2),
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
                            child: Material(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        localizations.skinBrowserError(
                                          "$error",
                                        ),
                                        style: TextStyle(
                                          color: scheme.onErrorContainer,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => unawaited(
                                        _model.load(
                                          reset: _model.skins.isEmpty,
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
                          sort: _model.sort,
                          onChanged: _onSearchChanged,
                          onSubmitted: (text) => unawaited(_runSearch(text)),
                          onSort: (sort) => unawaited(_runSort(sort)),
                          sortLabel: (sort) => _sortLabel(localizations, sort),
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
              child: _Credit(),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.handheld) return _buildHandheld(context);
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final error = _model.error;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(_gridPadding),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: localizations.skinBrowserSearchHint,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: _onSearchChanged,
                      onSubmitted: (text) => unawaited(_runSearch(text)),
                    ),
                  ),
                  PopupMenuButton<SkinSort>(
                    tooltip: localizations.skinBrowserSort,
                    icon: const Icon(Icons.sort),
                    initialValue: _model.sort,
                    onSelected: (sort) => unawaited(_runSort(sort)),
                    itemBuilder: (context) => [
                      for (final sort in SkinSort.values)
                        CheckedPopupMenuItem<SkinSort>(
                          value: sort,
                          checked: sort == _model.sort,
                          child: Text(_sortLabel(localizations, sort)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  _model.skins.isEmpty &&
                      !_model.loading &&
                      !_model.hasMore &&
                      error == null
                  ? Center(child: Text(localizations.skinBrowserNoResults))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        _gridWidth = constraints.maxWidth - 2 * _gridPadding;
                        final grid = GridView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(
                            horizontal: _gridPadding,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: _tileMaxWidth,
                                mainAxisExtent: _tileHeight,
                                mainAxisSpacing: _tileSpacing,
                                crossAxisSpacing: _tileSpacing,
                              ),
                          itemCount: _model.skins.length,
                          itemBuilder: (context, index) => _SkinTile(
                            key: ValueKey(_model.skins[index].id),
                            model: _model,
                            skin: _model.skins[index],
                            onOpen: () => unawaited(_openPreview(index)),
                            handheld: false,
                          ),
                        );
                        return grid;
                      },
                    ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        localizations.skinBrowserError("$error"),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => unawaited(
                        _model.load(reset: _model.skins.isEmpty),
                      ),
                      child: Text(localizations.skinBrowserRetry),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Expanded(child: _Credit()),
                  if (_model.loading)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The floating controls of the phone browser: a search bar, and beside it
/// a separate button that picks the sort order. Both take the theme's own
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
    final localizations = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: SearchBar(
            controller: search,
            hintText: localizations.skinBrowserSearchHint,
            leading: const Icon(Icons.search),
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            trailing: [
              ListenableBuilder(
                listenable: search,
                builder: (context, _) => search.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: localizations.skinBrowserClear,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          search.clear();
                          onSubmitted("");
                        },
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        MenuAnchor(
          alignmentOffset: const Offset(0, -8),
          menuChildren: [
            for (final option in SkinSort.values)
              MenuItemButton(
                // A check marks the current order; the others keep the
                // space so the words line up.
                leadingIcon: option == sort
                    ? const Icon(Icons.check)
                    : const SizedBox.square(dimension: 24),
                onPressed: () => onSort(option),
                child: Text(sortLabel(option)),
              ),
          ],
          builder: (context, controller, _) => FloatingActionButton(
            heroTag: null,
            tooltip: localizations.skinBrowserSort,
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: const Icon(Icons.sort),
          ),
        ),
      ],
    );
  }
}

/// Where the skins come from, with the archive's name as a link that opens
/// its page in the browser.
class _Credit extends StatefulWidget {
  const _Credit();

  @override
  State<_Credit> createState() => _CreditState();
}

class _CreditState extends State<_Credit> {
  final _tap = TapGestureRecognizer();

  @override
  void initState() {
    super.initState();
    _tap.onTap = () => unawaited(
      launchUrl(
        ArchiveSkinLibrary.collectionUrl,
        mode: LaunchMode.externalApplication,
      ),
    );
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    final text = localizations.skinBrowserCredit;
    final link = localizations.skinBrowserCreditLink;
    final at = text.indexOf(link);
    // A translation that leaves the link out reads as plain text.
    final message = at < 0
        ? Text(text, style: style)
        : Text.rich(
            TextSpan(
              style: style,
              children: [
                TextSpan(text: text.substring(0, at)),
                TextSpan(
                  text: link,
                  recognizer: _tap,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
                TextSpan(text: text.substring(at + link.length)),
              ],
            ),
          );
    return Row(
      children: [
        Icon(Icons.info_outline, size: 16, color: style?.color),
        const SizedBox(width: 8),
        Expanded(child: message),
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
    this.fit = BoxFit.contain,
  });

  final _SkinBrowserModel model;
  final ArchiveSkin skin;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: model.screenshot(skin),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: fit,
            filterQuality: FilterQuality.none,
            errorBuilder: (context, _, _) =>
                const Icon(Icons.broken_image_outlined),
          );
        }
        if (snapshot.hasError) return const Icon(Icons.broken_image_outlined);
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
      child: CircularProgressIndicator(strokeWidth: 2),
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

  final _SkinBrowserModel model;
  final ArchiveSkin skin;

  /// Smaller, to sit in the footer of a tile.
  final bool compact;

  /// A button with words beside the icon, for the large preview.
  final bool labeled;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        if (model.installing.contains(skin.id)) {
          if (labeled) {
            return FilledButton.tonalIcon(
              onPressed: null,
              icon: const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              label: Text(localizations.skinBrowserDownloading),
            );
          }
          return const Padding(
            padding: EdgeInsets.all(10),
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final failure = model.failed[skin.id];
        final installed = model.installed.contains(skin.id);
        if (labeled) {
          return FilledButton.icon(
            onPressed: installed ? null : () => unawaited(model.download(skin)),
            icon: Icon(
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
        return IconButton.filledTonal(
          style: compact
              ? IconButton.styleFrom(
                  minimumSize: const Size.square(32),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : null,
          iconSize: compact ? 18 : null,
          tooltip: failure != null
              ? localizations.skinBrowserError("$failure")
              : installed
              ? localizations.skinBrowserInstalled
              : localizations.skinBrowserInstall,
          icon: Icon(
            failure != null
                ? Icons.refresh
                : installed
                ? Icons.check
                : Icons.download,
          ),
          onPressed: installed ? null : () => unawaited(model.download(skin)),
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

  final _SkinBrowserModel model;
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

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final skin = widget.skin;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: InkWell(
                onTap: widget.onOpen,
                // A magnifier: clicking opens the larger preview.
                mouseCursor: SystemMouseCursors.zoomIn,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _SkinImage(model: model, skin: skin),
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
            // Shown on hover, and always for a skin that is busy, done or
            // failed, so its state is never hidden.
            if (!widget.handheld)
              ListenableBuilder(
                listenable: model,
                builder: (context, _) {
                  final stateful =
                      model.installing.contains(skin.id) ||
                      model.installed.contains(skin.id) ||
                      model.failed.containsKey(skin.id);
                  return Positioned(
                    top: 2,
                    right: 2,
                    child: Visibility(
                      visible: _hovered || stateful,
                      child: _DownloadButton(model: model, skin: skin),
                    ),
                  );
                },
              ),
          ],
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
  });

  final _SkinBrowserModel model;
  final _PreviewPosition position;

  /// Whether a sideways swipe steps through the skins.
  final bool swipe;

  /// Whether tapping the picture opens it full screen.
  final bool fullScreen;

  @override
  State<_SkinPreview> createState() => _SkinPreviewState();
}

class _SkinPreviewState extends State<_SkinPreview> {
  int get _index => widget.position.index;

  bool _canStep(int delta) {
    final next = _index + delta;
    if (next < 0) return false;
    return next < widget.model.skins.length || widget.model.hasMore;
  }

  Future<void> _step(int delta) async {
    final model = widget.model;
    final next = _index + delta;
    if (next < 0) return;
    if (next >= model.skins.length) {
      if (!model.hasMore) return;
      await model.load(reset: false);
      if (!mounted || next >= model.skins.length) return;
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
    final localizations = AppLocalizations.of(context);
    final model = widget.model;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final skin = model.skins[math.min(_index, model.skins.length - 1)];
        return Focus(
          autofocus: true,
          onKeyEvent: _onKey,
          child: Dialog(
            insetPadding: const EdgeInsets.all(16),
            child: GestureDetector(
              // The space around a small picture swipes too.
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: widget.swipe
                  ? (details) {
                      final speed = details.primaryVelocity ?? 0;
                      if (speed != 0) unawaited(_step(speed < 0 ? 1 : -1));
                    }
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 640,
                  maxHeight: 480,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: localizations.skinBrowserPrevious,
                      icon: const Icon(Icons.chevron_left),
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
                              style: Theme.of(context).textTheme.titleMedium,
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
                                          MaterialPageRoute(
                                            fullscreenDialog: true,
                                            builder: (_) => _FullScreenSkin(
                                              model: model,
                                              skin: skin,
                                            ),
                                          ),
                                        ),
                                      )
                                    : null,
                                child: _SkinImage(model: model, skin: skin),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Center(
                              child: _DownloadButton(
                                model: model,
                                skin: skin,
                                labeled: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: localizations.skinBrowserNext,
                      icon: const Icon(Icons.chevron_right),
                      onPressed: _canStep(1) ? () => unawaited(_step(1)) : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A skin's picture filling the screen, which can be pinched to zoom.
class _FullScreenSkin extends StatelessWidget {
  const _FullScreenSkin({required this.model, required this.skin});

  final _SkinBrowserModel model;
  final ArchiveSkin skin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The picture runs under the bar, so it fills the whole window.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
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
            child: _SkinImage(model: model, skin: skin, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }
}
