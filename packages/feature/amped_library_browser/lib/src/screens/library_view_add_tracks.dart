import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons, MaterialType, Theme;

import "../generated/library_browser_localizations.dart";
import "library_view_chrome.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// The sheet that picks tracks of the library to add to a saved playlist: the
/// library's search, the sources to pick from when there are several, and a
/// list of tracks to tick. Nothing is added until the button at the bottom
/// is tapped.
class AddTracksSheet extends StatefulWidget {
  const AddTracksSheet({
    super.key,
    required this.colors,
    required this.localizations,
    required this.playlistName,
    required this.sources,
    required this.inPlaylist,
    required this.onAdd,
    this.onAddQueue,
  });

  final PlEditConfig colors;
  final LibraryBrowserLocalizations localizations;
  final String playlistName;

  /// The sources that list tracks, to pick from.
  final List<LibrarySource> sources;

  /// The locations the playlist has already.
  final Set<String> inPlaylist;

  /// Called with the paths picked, in the order they were picked.
  final ValueChanged<List<String>> onAdd;

  /// Adds the player's playlist instead, if that can be done.
  final VoidCallback? onAddQueue;

  /// Opens the sheet from [context].
  static Future<void> show(
    BuildContext context, {
    required PlEditConfig colors,
    required LibraryBrowserLocalizations localizations,
    required String playlistName,
    required List<LibrarySource> sources,
    required Set<String> inPlaylist,
    required ValueChanged<List<String>> onAdd,
    VoidCallback? onAddQueue,
  }) {
    // On glass the sheet takes the app's own look, as the library's other
    // sheets do: the skin's fill would cover the glass.
    final glass = platformSheetLook == PlatformLook.drawnGlass;
    return showPlatformSheet<void>(
      // The library's skin colors theme only the library, not what opens
      // above it.
      context: glass
          ? Navigator.of(context, rootNavigator: true).context
          : context,
      backgroundColor: colors.normalBg,
      shape: Border(top: BorderSide(color: colors.normal, width: 2)),
      builder: (sheet) {
        final scheme = Theme.of(sheet).colorScheme;
        final shown = glass
            ? colors.copyWith(
                normal: scheme.onSurface,
                current: scheme.onSurface,
                normalBg: scheme.surfaceContainerLow,
                selectedBg: scheme.primaryContainer,
                fontName: "",
              )
            : colors;
        final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
        return PlatformMaterial(
          type: glass ? MaterialType.transparency : MaterialType.canvas,
          color: glass ? null : colors.normalBg,
          textStyle: glass
              ? Theme.of(sheet).textTheme.bodyMedium?.copyWith(
                  color: shown.normal,
                )
              : TextStyle(color: shown.normal, fontFamily: font),
          child: SizedBox(
            height: MediaQuery.sizeOf(sheet).height * 0.9,
            child: AddTracksSheet(
              colors: shown,
              localizations: localizations,
              playlistName: playlistName,
              sources: sources,
              inPlaylist: inPlaylist,
              onAdd: (paths) {
                Navigator.of(sheet).pop();
                onAdd(paths);
              },
              onAddQueue: onAddQueue == null
                  ? null
                  : () {
                      Navigator.of(sheet).pop();
                      onAddQueue();
                    },
            ),
          ),
        );
      },
    );
  }

  /// The most tracks listed at once; the search narrows them.
  static const int listed = 300;

  @override
  State<AddTracksSheet> createState() => AddTracksSheetState();
}

class AddTracksSheetState extends State<AddTracksSheet> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _focus = FocusNode();
  final List<String> _picked = [];
  late LibrarySource _source = widget.sources.first;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<TrackTags> get _tracks =>
      _source.library
          ?.search(query: _query.text)
          .take(AddTracksSheet.listed)
          .toList() ??
      const [];

  void _toggle(String path) => setState(() {
    if (!_picked.remove(path)) _picked.add(path);
  });

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final l = widget.localizations;
    final tracks = _tracks;
    final dim = colors.normal.withAlpha(170);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Text(
            l.mlPlaylistPickTitle(widget.playlistName),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.current,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: LibrarySearchBar(
            controller: _query,
            focusNode: _focus,
            colors: colors,
            hint: l.mlSearch,
            height: 40,
          ),
        ),
        if (widget.sources.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              children: [
                for (final source in widget.sources)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TouchButton(
                      key: ValueKey("pick-source:${source.id}"),
                      colors: colors,
                      label: source.label,
                      active: source.id == _source.id,
                      onTap: () => setState(() => _source = source),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: tracks.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    l.mlPlaylistPickNone,
                    style: TextStyle(color: dim),
                  ),
                )
              : ListView.builder(
                  key: const ValueKey("pick-tracks"),
                  itemCount: tracks.length,
                  itemBuilder: (context, i) {
                    final track = tracks[i];
                    final picked = _picked.contains(track.path);
                    final have = widget.inPlaylist.contains(track.path);
                    return GestureDetector(
                      key: ValueKey("pick:${track.path}"),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _toggle(track.path),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: picked ? colors.selectedBg : null,
                          border: Border(
                            bottom: BorderSide(
                              color: colors.normal.withAlpha(40),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: picked ? colors.current : null,
                                  border: Border.all(
                                    color: colors.normal,
                                    width: 2,
                                  ),
                                ),
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: picked
                                      ? PlatformGlyph(
                                          Icons.check,
                                          size: 16,
                                          color: colors.selectedBg,
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title ?? TrackItem.label(track),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.normal,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      [
                                        ?track.artist,
                                        ?track.album,
                                      ].join(" · "),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: dim,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (have)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    l.mlPlaylistPickInPlaylist,
                                    style: TextStyle(color: dim, fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (widget.onAddQueue case final queue?)
                TouchButton(
                  key: const ValueKey("pick-queue"),
                  colors: colors,
                  label: l.mlPlaylistPickQueue,
                  onTap: queue,
                ),
              if (_query.text.isNotEmpty && tracks.isNotEmpty)
                TouchButton(
                  key: const ValueKey("pick-shown"),
                  colors: colors,
                  label: l.mlPlaylistPickShown,
                  onTap: () => setState(() {
                    for (final track in tracks) {
                      if (!_picked.contains(track.path))
                        _picked.add(track.path);
                    }
                  }),
                ),
              TouchButton(
                key: const ValueKey("pick-add"),
                colors: colors,
                label: l.mlPlaylistPickAdd(_picked.length),
                active: _picked.isNotEmpty,
                enabled: _picked.isNotEmpty,
                onTap: () => widget.onAdd(List.of(_picked)),
              ),
            ],
          ),
        ),
        SizedBox(height: max(0, MediaQuery.viewInsetsOf(context).bottom)),
      ],
    );
  }
}
