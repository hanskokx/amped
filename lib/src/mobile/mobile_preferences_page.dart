import "dart:async";
import "dart:math";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show SourcesStep, mediaSourcesPreferences;
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../app/preferences_screen.dart";
import "mobile_home_widget.dart";
import "mobile_preferences_pages.dart";
import "mobile_shell.dart";
import "mobile_sources_page.dart";

/// The settings that apply on a phone or tablet. Narrow, one flat list of
/// every page's sections, with one header over it that names the section at
/// the top, is pushed out by the next section's name as it arrives, and opens
/// a menu to jump to another; wide, the same sidebar screen the desktop dialog
/// shows. Either way, everything is kept inside the safe area: a folding phone
/// has an inset at its side.
class MobilePreferencesPage extends StatefulWidget {
  const MobilePreferencesPage({required this.shell, super.key});

  final MobileShell shell;

  /// From here up the screen is wide enough for the sidebar layout: the
  /// "expanded" width of the Material window size classes, which a
  /// foldable opened flat reaches.
  static const double wideWidth = 840;

  @override
  State<MobilePreferencesPage> createState() => _MobilePreferencesPageState();
}

class _MobilePreferencesPageState extends State<MobilePreferencesPage> {
  /// The phone's pages, in order; the header menu and the list show them.
  late final List<MobilePreferencePage> _pages = mobilePreferencePages(
    widget.shell,
  );

  /// Each page's header in the list, to jump to and to follow.
  final Map<PreferencesPage, GlobalKey> _sections = {};
  final ScrollController _scroll = ScrollController();
  final GlobalKey _list = GlobalKey();

  /// What the header over the list shows, as the list scrolls.
  final ValueNotifier<_HeaderState> _header = ValueNotifier(_noHeaderState);

  /// Where each page's header was, from the top of the list, when last
  /// measured at [_measuredAt] pixels of scroll; null for one not built.
  List<double?> _tops = const [];
  double _measuredAt = 0;
  bool _measureQueued = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // The Media Library's page shows the saved settings; read them once, so
    // the page starts from what the library was left with, not the defaults.
    if (!widget.shell.libraryViewSettingsRead) {
      unawaited(widget.shell.readLibraryViewSettings());
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _header.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Where the headers are now: where they were, moved by the scroll since,
    // so that the header over the list keeps pace with it, not a frame behind.
    _update();
    if (_measureQueued) return;
    _measureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureQueued = false;
      _measure();
    });
  }

  /// Reads where the headers are, from the top of the list.
  void _measure() {
    if (!mounted || !_scroll.hasClients) return;
    final list = _list.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.attached) return;
    final top = list.localToGlobal(Offset.zero).dy;
    _tops = [
      for (final page in _pages)
        switch (_sections[page.spec.page]?.currentContext?.findRenderObject()) {
          final RenderBox box when box.attached =>
            box.localToGlobal(Offset.zero).dy - top,
          _ => null,
        },
    ];
    _measuredAt = _scroll.position.pixels;
    _update();
  }

  /// Works out which section is at the top and how far the next one's header
  /// has come up to take its place.
  void _update() {
    if (_tops.isEmpty || !_scroll.hasClients) return;
    final pixels = _scroll.position.pixels;
    final shift = pixels - _measuredAt;
    final tops = [for (final top in _tops) top == null ? null : top - shift];
    var current = -1;
    for (final (index, top) in tops.indexed) {
      if (top != null && top <= 0.5) current = index;
    }
    if (current < 0) {
      // None built has reached the top: the section is the one before the
      // first built, which is further down.
      final first = tops.indexWhere((top) => top != null);
      if (first < 0) return;
      current = max(0, first - 1);
    }
    final next = current + 1 < tops.length ? tops[current + 1] : null;
    final push = next != null && next < _arrival ? next : double.infinity;
    final state = (current: current, push: push, scrolled: pixels > 0.5);
    if (state != _header.value) _header.value = state;
  }

  /// Scrolls the list to [page]'s section.
  void _goTo(PreferencesPage page) {
    final section = _sections[page]?.currentContext;
    if (section == null) return;
    unawaited(
      Scrollable.ensureVisible(
        section,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  GlobalKey _sectionKey(PreferencesPage page) =>
      _sections.putIfAbsent(page, GlobalKey.new);

  /// Whether the screen was wide at the last build, to tell a fold.
  bool? _wasWide;

  /// The screen went from wide to narrow or back. The sheet that picks a kind
  /// of source over the wide page becomes the page of its own for it. The
  /// Media Sources' own page, however it was reached, becomes their page here,
  /// with the sheet if it was picking; one with a form open is left alone.
  void _folded({required bool wide}) {
    if (!mounted) return;
    final shell = widget.shell;
    final navigator = Navigator.of(context);
    if (!wide && shell.sourceSheetOpen) {
      navigator.pop();
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => MobileSourcesPage(shell: shell, adding: true),
          ),
        ),
      );
    } else if (wide) {
      final route = shell.sourcesRoute;
      if (route == null ||
          !route.isActive ||
          shell.sourcesStep == SourcesStep.form) {
        return;
      }
      final picking = shell.sourcesStep == SourcesStep.picking;
      shell.sourcesRoute = null;
      navigator.removeRoute(route);
      shell.preferences.select(mediaSourcesPreferences);
      if (picking) setState(() => shell.addSourceRequests++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final isWide =
        MediaQuery.sizeOf(context).width >= MobilePreferencesPage.wideWidth;
    if (_wasWide != null && _wasWide != isWide) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _folded(wide: isWide),
      );
    }
    _wasWide = isWide;
    if (isWide) {
      return PlatformScaffold(
        appBar: PlatformAppBar(
          title: Text(shell.localizations.mobilePreferencesTitle),
        ),
        // Nothing under the inset at the side. The pages scroll under the one
        // at the bottom, and end clear of it.
        body: SafeArea(
          top: false,
          bottom: false,
          child: PreferencesScreen(
            navigation: shell.preferences,
            registry: shell.preferencePages,
          ),
        ),
      );
    }
    final localizations = shell.localizations;
    // The controls are the platform's own, as on the wide screen.
    return PlatformLookPreview(
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          title: Text(localizations.mobilePreferencesTitle),
        ),
        // The sides are kept clear here; the list scrolls under the bottom
        // inset, and ends clear of it, so no strip of the screen is left empty.
        body: SafeArea(
          top: false,
          bottom: false,
          child: ListenableBuilder(
            // The sections show the settings of each of these, and rebuild when
            // any changes.
            listenable: Listenable.merge([
              shell,
              shell.player,
              shell.backupSettings,
              shell.libraryPreferencesChanged,
              Injector.instance<AppearanceService>(),
              Injector.instance<HomeWidgetStyleSetting>(),
              ?shell.sources.downloadSettings,
            ]),
            builder: (context, _) => StreamBuilder<Object?>(
              stream: shell.updates?.stream,
              builder: (context, _) => LayoutBuilder(
                key: _list,
                builder: (context, box) {
                  // No wider than a readable column on a tablet.
                  final margin = max(0.0, (box.maxWidth - maxContentWidth) / 2);
                  final bottom = MediaQuery.viewPaddingOf(context).bottom;
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _measure(),
                  );
                  final theme = Theme.of(context);
                  return Stack(
                    children: [
                      // A section folding away or coming back moves the headers.
                      NotificationListener<SizeChangedLayoutNotification>(
                        onNotification: (_) {
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => _measure(),
                          );
                          return false;
                        },
                        child: CustomScrollView(
                          controller: _scroll,
                          slivers: [
                            for (final (index, page) in _pages.indexed) ...[
                              // The name of the section, in the flow of the list.
                              // The header over the list takes its place at the top.
                              SliverToBoxAdapter(
                                child: _InlineHeader(
                                  key: _sectionKey(page.spec.page),
                                  index: index,
                                  state: _header,
                                  page: page,
                                  localizations: localizations,
                                  margin: margin,
                                ),
                              ),
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  margin + 16,
                                  12,
                                  margin + 16,
                                  page == _pages.last ? bottom + 24 : 8,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (page.hint?.call(localizations)
                                          case final hint?) ...[
                                        Text(
                                          hint,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      for (final group in page.groups(
                                        localizations,
                                      )) ...[
                                        MobilePreferencesGroupView(
                                          group: group,
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: _HeaderOverlay(
                          key: const ValueKey("preferences-header"),
                          state: _header,
                          pages: _pages,
                          localizations: localizations,
                          margin: margin,
                          onSelect: _goTo,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The height of a section's header, in the list and over it.
const double _headerHeight = 64;

/// How far below the top the next section's header is when it starts to
/// arrive: just past the header and the fade under it.
const double _arrival = _headerHeight + 20;

/// The distance from one name to the next, as the one pushes the other: the
/// height of a name, and a little room between them.
const double _spacing = 56;

/// What the header over the list shows.
typedef _HeaderState = ({int current, double push, bool scrolled});

/// The first section at the top, with nothing arriving and nothing scrolled.
const _HeaderState _noHeaderState = (
  current: 0,
  push: double.infinity,
  scrolled: false,
);

/// A section's name in the flow of the list, where the header over the list
/// is not yet. While that header is drawing it, as it arrives, this one steps
/// aside: there is one name, not two.
class _InlineHeader extends StatelessWidget {
  const _InlineHeader({
    required this.index,
    required this.state,
    required this.page,
    required this.localizations,
    required this.margin,
    super.key,
  });

  final int index;
  final ValueNotifier<_HeaderState> state;
  final MobilePreferencePage page;
  final AppLocalizations localizations;
  final double margin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _headerHeight,
      child: ValueListenableBuilder<_HeaderState>(
        valueListenable: state,
        builder: (context, state, child) {
          final arriving = state.current + 1 == index && state.push.isFinite;
          return Opacity(opacity: arriving ? 0 : 1, child: child);
        },
        child: Semantics(
          header: true,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: margin + 16),
            child: _HeaderName(
              page: page,
              localizations: localizations,
              // As it is in the list.
              arrived: 0,
            ),
          ),
        ),
      ),
    );
  }
}

/// The header over the list: a button, on a tonal surface, that opens a menu
/// of the other sections. It names the section at the top; the name of the
/// next comes up from below, over the fade under the header and beneath the
/// button's sign, and pushes the old name out through the top as it does.
class _HeaderOverlay extends StatelessWidget {
  const _HeaderOverlay({
    required this.state,
    required this.pages,
    required this.localizations,
    required this.margin,
    required this.onSelect,
    super.key,
  });

  final ValueNotifier<_HeaderState> state;
  final List<MobilePreferencePage> pages;
  final AppLocalizations localizations;

  /// The room at each side, for a wide screen's column.
  final double margin;
  final ValueChanged<PreferencesPage> onSelect;

  /// The room the pill has above and below it in the header.
  static const double _gap = 8;
  static const double _pill = _headerHeight - 2 * _gap;

  /// How much of the way into the pill a name [push] from the top has come:
  /// 0 as it starts to arrive, 1 once it is in.
  static double arrived(double push) =>
      ((_arrival - push) / (_arrival - 24)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = theme.scaffoldBackgroundColor;
    final inset = margin + 16;
    return ValueListenableBuilder<_HeaderState>(
      valueListenable: state,
      builder: (context, state, _) {
        final current = pages[state.current];
        final next = state.current + 1 < pages.length
            ? pages[state.current + 1]
            : null;
        final push = state.push;
        final title = current.spec.title(localizations);
        return SizedBox(
          height: _headerHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // The ground the header is on: nothing shows through it.
              Positioned.fill(
                child: IgnorePointer(child: ColoredBox(color: background)),
              ),
              // Once the list runs beneath, what is under the header fades out
              // below it, with no edge to cut it off.
              if (state.scrolled)
                Positioned(
                  left: 0,
                  right: 0,
                  top: _headerHeight,
                  height: _arrival - _headerHeight,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [background, background.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                ),
              // The button: its splash and its touch target are the pill.
              Positioned(
                left: inset,
                right: inset,
                top: _gap,
                height: _pill,
                child: LayoutBuilder(
                  builder: (context, box) => Semantics(
                    button: true,
                    label: title,
                    hint: localizations.mobilePreferencesJumpTo,
                    excludeSemantics: true,
                    child: PlatformMaterial(
                      color: scheme.secondaryContainer,
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(16),
                      child: PlatformPopupMenuButton<PreferencesPage>(
                        borderRadius: BorderRadius.circular(16),
                        tooltip: localizations.mobilePreferencesJumpTo,
                        position: PopupMenuPosition.under,
                        // As wide as the button, just under it.
                        offset: const Offset(0, 4),
                        constraints: BoxConstraints.tightFor(
                          width: box.maxWidth,
                        ),
                        color: Color.alphaBlend(
                          scheme.primary.withValues(alpha: 0.12),
                          scheme.surfaceContainerHigh,
                        ),
                        elevation: 6,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: scheme.outlineVariant),
                        ),
                        onSelected: onSelect,
                        // The other sections: this one is the header itself.
                        // Each says what is in it, so a jump is not a guess.
                        itemBuilder: (context) => [
                          for (final entry in pages)
                            if (entry != current)
                              PlatformPopupMenuItem<PreferencesPage>(
                                value: entry.spec.page,
                                height: 64,
                                child: _MenuEntry(
                                  icon: entry.spec.icon ?? Icons.tune,
                                  title: entry.spec.title(localizations),
                                  hint: entry.summary?.call(localizations),
                                ),
                              ),
                        ],
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              // The names: the old one, cut off at the pill as it goes out
              // through the top, and the next, coming up from below.
              Positioned(
                left: inset + 16,
                right: inset + 16 + 24 + 8,
                top: _gap,
                height: _pill,
                child: IgnorePointer(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRect(
                        child: Transform.translate(
                          // Pushed by the next, from where they meet.
                          offset: Offset(
                            0,
                            push.isFinite ? min(0.0, push - _spacing) : 0,
                          ),
                          child: _HeaderName(
                            page: current,
                            localizations: localizations,
                          ),
                        ),
                      ),
                      if (next != null && push.isFinite)
                        // Where its name in the list is, and as it looks
                        // there, until it is in the pill, where it looks as
                        // the pill's names do: no step from one to the other.
                        Transform.translate(
                          offset: Offset(-16 * (1 - arrived(push)), push),
                          child: _HeaderName(
                            page: next,
                            localizations: localizations,
                            arrived: arrived(push),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // The button's sign, over the names that pass under it.
              Positioned(
                right: inset + 16,
                top: _gap,
                height: _pill,
                child: IgnorePointer(
                  child: PlatformGlyph(
                    Icons.unfold_more,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A section's icon and name. [arrived] is 0 as the list shows them, and 1 as
/// the header over the list does: on its tonal surface.
class _HeaderName extends StatelessWidget {
  const _HeaderName({
    required this.page,
    required this.localizations,
    this.arrived = 1,
  });

  final MobilePreferencePage page;
  final AppLocalizations localizations;
  final double arrived;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme.titleLarge;
    final icon = Color.lerp(
      scheme.primary,
      scheme.onSecondaryContainer,
      arrived,
    );
    final name = Color.lerp(
      text?.color ?? scheme.onSurface,
      scheme.onSecondaryContainer,
      arrived,
    );
    return SizedBox(
      height: _HeaderOverlay._pill,
      child: Row(
        children: [
          PlatformGlyph(page.spec.icon ?? Icons.tune, color: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              page.spec.title(localizations),
              style: text?.copyWith(color: name),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// A section in the header's menu: its icon, name, and what is in it.
class _MenuEntry extends StatelessWidget {
  const _MenuEntry({required this.icon, required this.title, this.hint});

  final IconData icon;
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        PlatformGlyph(icon, color: theme.colorScheme.primary),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
