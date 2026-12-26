import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/gestures.dart" show kDoubleTapTimeout;
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart"
    show CircularProgressIndicator, Icons, LinearProgressIndicator;
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_podcast_search.dart" show AddPodcastButton;
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// Gives [child] an [Overlay] of its own: dragging a track needs one, and
/// the library window has no [Navigator] to supply it.
class WithOverlay extends StatefulWidget {
  const WithOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<WithOverlay> createState() => WithOverlayState();
}

class WithOverlayState extends State<WithOverlay> {
  late final OverlayEntry _entry = OverlayEntry(
    builder: (context) => widget.child,
  );

  @override
  void didUpdateWidget(WithOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}

class SearchRow extends StatelessWidget {
  const SearchRow({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.colors,
    required this.label,
    this.clearLabel,
    this.leading,
    this.trailing,
    this.tools = const [],
    this.short = false,
    this.compact = false,
    this.localizations,
    this.sortChoices = const [],
    this.sortAscending,
    this.onFlipSort,
    this.toggles = const [],
  });

  /// On a phone: the layout, sort and filters are in the View sheet
  /// behind one button, with [localizations] for its words.
  final bool compact;
  final AppLocalizations? localizations;
  final List<NativeMenuItem> sortChoices;
  final bool? sortAscending;
  final VoidCallback? onFlipSort;

  /// On a phone: filters shown in the sheet as rows with a switch, in place
  /// of [trailing].
  final List<ViewToggle> toggles;

  final TextEditingController controller;
  final FocusNode focusNode;
  final PlEditConfig colors;
  final String label;

  /// By touch: what the button that empties the field does.
  final String? clearLabel;

  /// What comes before the label, such as the layout buttons.
  final Widget? leading;

  /// What comes after the search field, such as the sort and filter.
  final Widget? trailing;

  /// By touch: whether the field and the buttons have to share a line.
  final bool short;

  /// By touch: buttons after the leading ones.
  final List<Widget> tools;

  /// Narrower than this, the trailing controls go on a line of their own.
  static const double _narrow = 560;

  /// Narrower than this, the leading buttons go on a line of their own.
  static const double _stackBelow = 240;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Builder(
        builder: (context) => Touch.of(context)
            ? LayoutBuilder(
                builder: (context, box) {
                  final field = LibrarySearchBar(
                    controller: controller,
                    focusNode: focusNode,
                    colors: colors,
                    hint: label,
                    clearLabel: clearLabel,
                    height: compact ? compactTarget : barHeight,
                  );
                  if (compact && localizations != null) {
                    return Padding(
                      padding: const EdgeInsets.all(3),
                      child: Row(
                        children: [
                          Expanded(child: field),
                          AddPodcastButton(
                            colors: colors,
                            height: compactTarget,
                            gap: 6,
                          ),
                          const SizedBox(width: 6),
                          ViewButton(
                            colors: colors,
                            spec: ViewSpec(
                              localizations: localizations!,
                              colors: colors,
                              layouts: leading is LayoutButtons
                                  ? leading as LayoutButtons
                                  : null,
                              sortChoices: sortChoices,
                              filters: toggles.isEmpty ? trailing : null,
                              toggles: toggles,
                              sortAscending: sortAscending,
                              onFlipSort: onFlipSort,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  // Side by side where both fit (a tablet), or where there is no
                  // height for two lines.
                  final wide = box.maxWidth >= _narrow + _stackBelow;
                  final sideBySide = wide || short;
                  // Side by side, the layout buttons go before the field, the rest after.
                  final buttons = [
                    if (!sideBySide) ?leading,
                    if (!sideBySide)
                      AddPodcastButton(colors: colors, height: barHeight),
                    ...tools,
                    ?trailing,
                  ];
                  final line = SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (i, button) in buttons.indexed) ...[
                          if (i > 0) const SizedBox(width: 4),
                          button,
                        ],
                      ],
                    ),
                  );
                  return Padding(
                    padding: const EdgeInsets.all(3),
                    child: sideBySide
                        ? Row(
                            children: [
                              if (leading != null) ...[
                                leading!,
                                const SizedBox(width: 6),
                              ],
                              Expanded(child: field),
                              AddPodcastButton(
                                colors: colors,
                                height: barHeight,
                                gap: 6,
                              ),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: box.maxWidth * (wide ? 0.6 : 0.55),
                                ),
                                child: line,
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [field, const SizedBox(height: 3), line],
                          ),
                  );
                },
              )
            : LayoutBuilder(
                builder: (context, box) {
                  final below = trailing != null && box.maxWidth < _narrow;
                  // Too narrow for the layout buttons and the field in a line: the
                  // buttons get one of their own.
                  final stacked = leading != null && box.maxWidth < _stackBelow;
                  final search = Row(
                    children: [
                      if (leading != null && !stacked) ...[
                        leading!,
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: LibrarySearchBar(
                          controller: controller,
                          focusNode: focusNode,
                          colors: colors,
                          hint: label,
                          clearLabel: clearLabel,
                        ),
                      ),
                      AddPodcastButton(colors: colors, gap: 6),
                      if (trailing != null && !below) ...[
                        const SizedBox(width: 6),
                        trailing!,
                      ],
                    ],
                  );
                  final field = stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: leading,
                            ),
                            const SizedBox(height: 3),
                            search,
                          ],
                        )
                      : search;
                  return Padding(
                    padding: const EdgeInsets.all(3),
                    child: below
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              field,
                              const SizedBox(height: 3),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: trailing,
                              ),
                            ],
                          )
                        : field,
                  );
                },
              ),
      ),
    ],
  );
}

/// Shows, over the library, that [library] is being read: a bar along the
/// top, and a spinner in the middle while there is nothing to list yet, in
/// case the status bar is out of sight.
class LibraryLoading extends StatelessWidget {
  const LibraryLoading({
    super.key,
    required this.library,
    required this.colors,
    this.message,
  });

  final MediaLibrary library;
  final PlEditConfig colors;

  /// What to say under the spinner while there is nothing to list yet, such
  /// as that a server is being contacted.
  final String? message;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      if (!library.scanning) return const SizedBox.shrink();
      return Positioned.fill(
        child: IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (library.isEmpty)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        key: const ValueKey("library-loading-spinner"),
                        color: colors.current,
                      ),
                      if (message case final message?) ...[
                        const SizedBox(height: 12),
                        Text(
                          message,
                          key: const ValueKey("library-loading-message"),
                          style: TextStyle(color: colors.normal),
                        ),
                      ],
                    ],
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: LinearProgressIndicator(
                  key: const ValueKey("library-loading"),
                  minHeight: 3,
                  color: colors.current,
                  backgroundColor: colors.normal.withAlpha(40),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The triangle before a heading that opens and folds: down while open.
class Disclosure extends StatelessWidget {
  const Disclosure({super.key, required this.open, required this.color});

  final bool open;
  final Color color;

  @override
  Widget build(BuildContext context) => PlatformGlyph(
    open ? Icons.arrow_drop_down : Icons.arrow_right,
    key: ValueKey(open ? "disclosure:open" : "disclosure:closed"),
    size: 14,
    color: color,
  );
}

/// One line of the compact library's menu: what it says, whether it is the
/// choice made (with the arrow of the sort direction, for a sorted column),
/// and what choosing it does. An empty label is a divider.
class MenuEntry {
  const MenuEntry({
    required this.label,
    required this.active,
    this.onTap,
    this.ascending,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  /// Which way a sorted column goes, shown by an arrow; null for no arrow.
  final bool? ascending;
}

/// The search field and the menu button of the compact library.
class CompactBar extends StatelessWidget {
  const CompactBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.colors,
    required this.entries,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final PlEditConfig colors;
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: barRadius,
              border: Border.all(color: colors.normal.withAlpha(140)),
              color: colors.normalBg,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              child: SizedBox(
                height: 14,
                child: SearchField(
                  controller: controller,
                  focusNode: focusNode,
                  colors: colors,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 3),
        CompactMenu(colors: colors, entries: entries),
      ],
    ),
  );
}

/// A small button that drops a list of choices under it.
class CompactMenu extends StatefulWidget {
  const CompactMenu({super.key, required this.colors, required this.entries});

  final PlEditConfig colors;
  final List<MenuEntry> entries;

  @override
  State<CompactMenu> createState() => CompactMenuState();
}

class CompactMenuState extends State<CompactMenu> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final text = DefaultTextStyle.of(context).style;
    return CompositedTransformTarget(
      link: _link,
      child: TapRegion(
        groupId: this,
        onTapOutside: (_) => _portal.hide(),
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 2),
            child: Align(
              alignment: Alignment.topRight,
              child: TapRegion(
                groupId: this,
                child: DefaultTextStyle(
                  style: text.copyWith(decoration: TextDecoration.none),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: barRadius,
                      color: colors.normalBg.withAlpha(255),
                      border: Border.all(color: legible(colors)),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 160,
                        maxHeight: 220,
                      ),
                      child: SingleChildScrollView(
                        child: IntrinsicWidth(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final entry in widget.entries)
                                if (entry.label.isEmpty)
                                  SizedBox(
                                    height: 5,
                                    child: Center(
                                      child: SizedBox(
                                        height: 1,
                                        child: ColoredBox(
                                          color: colors.normal.withAlpha(90),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Tap(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      entry.onTap?.call();
                                      _portal.hide();
                                    },
                                    child: ColoredBox(
                                      color: entry.active
                                          ? colors.selectedBg
                                          : colors.normalBg,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        child: Row(
                                          children: [
                                            if (entry.ascending case final up?
                                                when entry.active) ...[
                                              SortArrow(
                                                up,
                                                colors.current,
                                              ),
                                              const SizedBox(width: 3),
                                            ],
                                            Expanded(
                                              child: Text(
                                                entry.ascending == null &&
                                                        entry.active
                                                    ? "• ${entry.label}"
                                                    : entry.label,
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: entry.active
                                                      ? colors.current
                                                      : colors.normal,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Tap(
            behavior: HitTestBehavior.opaque,
            onTap: () => _portal.isShowing ? _portal.hide() : _portal.show(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: barRadius,
                color: colors.normalBg,
                border: Border.all(color: colors.normal.withAlpha(90)),
              ),
              child: SizedBox(
                width: barButtonWidth,
                height: barButtonHeight,
                child: Center(
                  child: PlatformGlyph(
                    Icons.menu,
                    key: const ValueKey("compact-menu-icon"),
                    size: barIconSize,
                    color: colors.normal,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The two buttons that choose how movies and shows are ordered and which
/// are listed: each shows its choice, and a click goes on to the next.
class VideoControls extends StatelessWidget {
  const VideoControls({
    super.key,
    required this.colors,
    required this.sort,
    required this.filter,
    required this.shows,
    required this.onSort,
    required this.onFilter,
    required this.hide,
    required this.hideLabel,
    required this.hideTip,
    required this.onHide,
    this.onlyHide = false,
    this.onShowChoices,
  });

  /// Shows the choices of a dropdown outside the window, where the host can;
  /// without it they open in the library.
  final void Function(List<NativeMenuItem> choices)? onShowChoices;

  /// The toggle that leaves out what was watched (or listened to), and
  /// whether it is the only control.
  final bool hide;
  final String hideLabel;
  final String hideTip;
  final ValueChanged<bool> onHide;
  final bool onlyHide;

  final PlEditConfig colors;
  final VideoSort sort;
  final VideoFilter filter;
  final bool shows;
  final ValueChanged<VideoSort> onSort;
  final ValueChanged<VideoFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final l = LibraryBrowserLocalizations.of(context);
    final sortName = switch (sort) {
      VideoSort.name => l.mlVideoSortName,
      VideoSort.watched => l.mlVideoSortWatched,
      VideoSort.aired => l.mlVideoSortAired,
      VideoSort.added => l.mlVideoSortAdded,
    };
    final filterName = switch (filter) {
      VideoFilter.all => l.mlVideoFilterAll,
      VideoFilter.watching =>
        shows ? l.mlVideoFilterWatching : l.mlVideoFilterInProgress,
      VideoFilter.unwatched => l.mlVideoFilterUnwatched,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!onlyHide) ...[
          LibraryDropdownButton(
            key: const ValueKey("video-sort"),
            colors: colors,
            icon: Icons.sort,
            tip: "${l.mlVideoSortTip}: $sortName",
            active: sort != VideoSort.name,
            onShowChoices: onShowChoices,
            choices: [
              for (final own in VideoSort.values)
                NativeMenuItem(
                  label: switch (own) {
                    VideoSort.name => l.mlVideoSortName,
                    VideoSort.watched => l.mlVideoSortWatched,
                    VideoSort.aired => l.mlVideoSortAired,
                    VideoSort.added => l.mlVideoSortAdded,
                  },
                  checked: own == sort,
                  onSelected: () => onSort(own),
                ),
            ],
          ),
          const SizedBox(width: 2),
          LibraryDropdownButton(
            key: const ValueKey("video-filter"),
            colors: colors,
            icon: Icons.filter_list,
            tip: "${l.mlVideoFilterTip}: $filterName",
            active: filter != VideoFilter.all,
            onShowChoices: onShowChoices,
            choices: [
              for (final own in VideoFilter.values)
                NativeMenuItem(
                  label: switch (own) {
                    VideoFilter.all => l.mlVideoFilterAll,
                    VideoFilter.watching =>
                      shows
                          ? l.mlVideoFilterWatching
                          : l.mlVideoFilterInProgress,
                    VideoFilter.unwatched => l.mlVideoFilterUnwatched,
                  },
                  checked: own == filter,
                  onSelected: () => onFilter(own),
                ),
            ],
          ),
          const SizedBox(width: 2),
        ],
        _BarToggle(
          colors: colors,
          text: hideLabel,
          tip: hideTip,
          onTap: () => onHide(!hide),
          checked: hide,
        ),
      ],
    );
  }
}

/// The toggle of the video bar that hides what was watched: a box that says
/// whether it is on, and a name.
class _BarToggle extends StatelessWidget {
  const _BarToggle({
    required this.colors,
    required this.text,
    required this.tip,
    required this.onTap,
    required this.checked,
  });

  final PlEditConfig colors;
  final String text;
  final String tip;
  final VoidCallback onTap;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: checked ? colors.current : colors.normal,
      fontSize: 12,
      height: 1,
    );
    return HoverTip(
      message: tip,
      colors: colors,
      child: Tap(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          // A toggle has its box: no outline, nor a color when on.
          decoration: BoxDecoration(color: colors.normalBg),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SizedBox(
              height: (Touch.maybeOf(context)?.compact ?? false)
                  ? compactTarget
                  : barButtonHeight,
              child: Center(
                widthFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PlatformGlyph(
                      checked ? Icons.check_box : Icons.check_box_outline_blank,
                      key: ValueKey("hide-checkbox:$checked"),
                      size: barIconSize,
                      color: style.color,
                    ),
                    const SizedBox(width: 3),
                    Text(text, maxLines: 1, softWrap: false, style: style),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A button with an icon and a little arrow that opens a list to choose from:
/// natively where the host shows [onShowChoices], else below the button.
class LibraryDropdownButton extends StatefulWidget {
  const LibraryDropdownButton({
    required this.colors,
    required this.icon,
    required this.tip,
    required this.choices,
    required this.active,
    this.onShowChoices,
    super.key,
  });

  final PlEditConfig colors;
  final IconData icon;
  final String tip;
  final List<NativeMenuItem> choices;

  /// Whether a choice other than the first is made.
  final bool active;
  final void Function(List<NativeMenuItem> choices)? onShowChoices;

  @override
  State<LibraryDropdownButton> createState() => DropdownButtonState();
}

class DropdownButtonState extends State<LibraryDropdownButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();

  void _open() {
    if (widget.onShowChoices case final show?) {
      show(widget.choices);
    } else {
      _portal.isShowing ? _portal.hide() : _portal.show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final tint = widget.active ? colors.current : colors.normal;
    return CompositedTransformTarget(
      link: _link,
      child: TapRegion(
        groupId: this,
        onTapOutside: (_) => _portal.hide(),
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 3),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                groupId: this,
                child: IntrinsicWidth(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: barRadius,
                      color: colors.normalBg.withAlpha(255),
                      border: Border.all(color: legible(colors)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final choice in widget.choices)
                          Tap(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _portal.hide();
                              choice.onSelected?.call();
                            },
                            child: ColoredBox(
                              color: choice.checked
                                  ? colors.selectedBg
                                  : colors.normalBg,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Text(
                                  choice.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: choice.checked
                                        ? colors.current
                                        : colors.normal,
                                    fontSize: 12,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Semantics(
            button: true,
            label: widget.tip,
            excludeSemantics: true,
            child: HoverTip(
              message: widget.tip,
              colors: colors,
              child: Tap(
                behavior: HitTestBehavior.opaque,
                onTap: _open,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: barRadius,
                    color: widget.active ? colors.selectedBg : colors.normalBg,
                    border: Border.all(
                      color: colors.normal.withAlpha(widget.active ? 200 : 90),
                    ),
                  ),
                  child: SizedBox(
                    height: barButtonHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlatformGlyph(
                            widget.icon,
                            size: barIconSize,
                            color: tint,
                          ),
                          PlatformGlyph(
                            Icons.arrow_drop_down,
                            size: barIconSize,
                            color: tint,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A [GestureDetector] that shows the pointing hand over what it covers.
///
/// By touch a long press does what a right-click does, and a second tap soon
/// after the first is a double tap: the first acts at once, rather than after
/// the wait for a second one. While selecting, every tap is a single one.
class Tap extends StatefulWidget {
  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onLongPress,
    this.behavior,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onSecondaryTap;

  /// What a long press does by touch, where it is not what a right click does.
  final VoidCallback? onLongPress;
  final HitTestBehavior? behavior;

  @override
  State<Tap> createState() => TapState();
}

class TapState extends State<Tap> {
  /// Runs while a second tap counts as a double tap.
  Timer? _again;

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  void _touched() {
    if (_again?.isActive ?? false) {
      _again?.cancel();
      widget.onDoubleTap?.call();
      return;
    }
    _again = Timer(kDoubleTapTimeout, () {});
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final touch = Touch.maybeOf(context);
    final doubles =
        touch != null && !touch.selecting && widget.onDoubleTap != null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: doubles ? _touched : widget.onTap,
        onDoubleTap: touch == null ? widget.onDoubleTap : null,
        onSecondaryTap: widget.onSecondaryTap,
        onLongPress: touch == null
            ? null
            : widget.onLongPress ?? widget.onSecondaryTap,
        child: widget.child,
      ),
    );
  }
}

/// A section's heading in the tree of sources.
String sectionHeading(AppLocalizations l, LibrarySourceSection section) {
  // The headings live in the feature's own strings; the callers pass the
  // app's receiver, so the feature's is found by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  return section.label ??
      switch (section.kind) {
        LibrarySourceKind.local => l10n.mlSectionLocal,
        LibrarySourceKind.videos => l10n.mlSectionVideos,
        LibrarySourceKind.remote => l10n.mlSectionRemote,
        LibrarySourceKind.playlists => l10n.mlSectionPlaylists,
        LibrarySourceKind.podcasts => l10n.mlSectionPodcasts,
        LibrarySourceKind.audiobooks => l10n.mlSectionAudiobooks,
        LibrarySourceKind.statistics => l10n.mlSectionStatistics,
        LibrarySourceKind.discs => l10n.mlSectionDiscs,
        LibrarySourceKind.radio => l10n.mlSectionRadio,
      };
}

/// The tree of sources: each section's heading, with its sources under it.
/// The size of the icons of the source tree's rows.
const double sourceIconSize = 14;

/// Where the icon of a source starts: under the icon of its section, which
/// comes after the section's triangle. Its text, or that of a source with no
/// icon, starts where the section's text does.
const double iconInset = 3 + 14;
const double textInset = iconInset + sourceIconSize + 5;
