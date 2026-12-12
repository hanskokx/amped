import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/foundation.dart" show ValueListenable;
import "package:material_ui/material_ui.dart";

import "../classes/library_view_settings.dart";
import "library_view.dart";

/// The Media Library page of the Preferences dialog.
const PreferencesPage mediaLibraryPreferences = PreferencesPage("mediaLibrary");

/// Preferences > Media Library: how the library sorts and filters what it
/// lists. The library remembers what is picked in it, and what is picked here
/// changes that, the library taking it up at once.
class MediaLibraryPage extends StatelessWidget {
  const MediaLibraryPage({
    required this.changes,
    required this.settings,
    required this.onChange,
    super.key,
  });

  /// Notifies when the library's settings are changed from elsewhere.
  final ValueListenable<int> changes;

  /// The settings now.
  final LibraryViewSettings Function() settings;

  /// Changes the settings: what [edit] makes of them is kept, and the library
  /// takes it up.
  final void Function(
    LibraryViewSettings Function(LibraryViewSettings settings) edit,
  )
  onChange;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({
    required ValueListenable<int> changes,
    required LibraryViewSettings Function() settings,
    required void Function(
      LibraryViewSettings Function(LibraryViewSettings current) change,
    )
    onChange,
  }) => PreferencesPageSpec(
    page: mediaLibraryPreferences,
    title: (localizations) => localizations.mediaLibraryPreferences,
    icon: Icons.library_music_outlined,
    builder: (context, {required active}) => MediaLibraryPage(
      changes: changes,
      settings: settings,
      onChange: onChange,
    ),
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: changes,
    builder: (context, _, _) {
      final l = AppLocalizations.of(context);
      final current = settings();
      void change(
        LibraryViewSettings Function(LibraryViewSettings settings) edit,
      ) => onChange(edit);

      Widget section(String text, IconData icon, List<Widget> children) =>
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: PreferencesGroup(
              icon: icon,
              title: text,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          );

      /// A labeled choice among [values], each shown as [label] says.
      Widget choice<T>(
        String label,
        T value,
        List<T> values,
        String Function(T value) text,
        ValueChanged<T> onChanged,
      ) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            DropdownButton<T>(
              value: value,
              // A choice may be null ("as in the library"): picking it comes
              // here too.
              onChanged: (picked) => onChanged(picked as T),
              items: [
                for (final v in values)
                  DropdownMenuItem(value: v, child: Text(text(v))),
              ],
            ),
          ],
        ),
      );

      Widget toggle(String label, bool value, ValueChanged<bool> onChanged) =>
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(label),
            value: value,
            onChanged: onChanged,
          );

      String videoSort(VideoSort sort) => switch (sort) {
        VideoSort.name => l.mlVideoSortName,
        VideoSort.watched => l.mlVideoSortWatched,
        VideoSort.aired => l.mlVideoSortAired,
        VideoSort.added => l.mlVideoSortAdded,
      };
      String videoFilter(VideoFilter filter) => switch (filter) {
        VideoFilter.all => l.mlVideoFilterAll,
        VideoFilter.watching => l.mlVideoFilterInProgress,
        VideoFilter.unwatched => l.mlVideoFilterUnwatched,
      };

      // Music sorts by its own columns, or as the library has it (null).
      const musicSorts = <LibraryColumn?>[
        null,
        LibraryColumn.artist,
        LibraryColumn.album,
        LibraryColumn.title,
        LibraryColumn.length,
        LibraryColumn.genre,
        LibraryColumn.rating,
      ];
      const bookSorts = <LibraryColumn?>[
        null,
        LibraryColumn.album,
        LibraryColumn.title,
        LibraryColumn.length,
        LibraryColumn.progress,
        LibraryColumn.rating,
      ];
      const episodeSorts = <LibraryColumn>[
        LibraryColumn.album,
        LibraryColumn.title,
        LibraryColumn.published,
        LibraryColumn.length,
        LibraryColumn.progress,
        LibraryColumn.rating,
      ];

      return ContentWidthList(
        // A page of the desktop's Preferences, which fill the window.
        maxWidth: double.infinity,
        padding: const EdgeInsets.all(12),
        builder: (padding) => ListView(
          padding: padding,
          children: [
            PrefsHeading(
              icon: Icons.library_music_outlined,
              text: l.mediaLibraryPreferences,
              hint: l.mediaLibraryPrefsHint,
            ),
            section(l.mediaLibraryPrefsVideos, Icons.movie_outlined, [
              choice(
                l.mediaLibraryPrefsSortBy,
                current.videoSort,
                VideoSort.values,
                videoSort,
                (sort) => change((s) => s.copyWith(videoSort: sort)),
              ),
              choice(
                l.mediaLibraryPrefsShow,
                current.videoFilter,
                VideoFilter.values,
                videoFilter,
                (filter) => change((s) => s.copyWith(videoFilter: filter)),
              ),
              toggle(
                l.mlHideWatched,
                current.hideWatched,
                (on) => change((s) => s.copyWith(hideWatched: on)),
              ),
            ]),
            section(l.mediaLibraryPrefsMusic, Icons.music_note_outlined, [
              toggle(
                l.mediaLibraryPrefsParseCollaborators,
                current.parseCollaborators,
                (on) => change((s) => s.copyWith(parseCollaborators: on)),
              ),
              if (current.parseCollaborators)
                toggle(
                  l.mediaLibraryPrefsSplitAmpersands,
                  current.splitAmpersands,
                  (on) => change((s) => s.copyWith(splitAmpersands: on)),
                ),
              choice<LibraryColumn?>(
                l.mediaLibraryPrefsSortBy,
                current.musicSortColumn,
                musicSorts,
                (column) => column == null
                    ? l.mediaLibraryPrefsAsLibrary
                    : libraryColumnLabel(l, column, music: true),
                (column) => change(
                  (s) => column == null
                      ? s.copyWith(clearMusicSort: true)
                      : s.copyWith(musicSortColumn: column),
                ),
              ),
              toggle(
                l.mediaLibraryPrefsAscending,
                current.musicSortAscending,
                (on) => change((s) => s.copyWith(musicSortAscending: on)),
              ),
            ]),
            section(l.mediaLibraryPrefsPodcasts, Icons.podcasts, [
              choice(
                l.mediaLibraryPrefsSortBy,
                episodeSorts.contains(current.sortColumn)
                    ? current.sortColumn
                    : LibraryColumn.published,
                episodeSorts,
                (column) => libraryColumnLabel(l, column),
                (column) => change((s) => s.copyWith(sortColumn: column)),
              ),
              toggle(
                l.mediaLibraryPrefsAscending,
                current.sortAscending,
                (on) => change((s) => s.copyWith(sortAscending: on)),
              ),
            ]),
            section(
              l.mediaLibraryPrefsAudiobooks,
              Icons.headphones_outlined,
              [
                choice<LibraryColumn?>(
                  l.mediaLibraryPrefsSortBy,
                  bookSorts.contains(current.bookSortColumn)
                      ? current.bookSortColumn
                      : null,
                  bookSorts,
                  (column) => column == null
                      ? l.mediaLibraryPrefsBookDefault
                      : libraryColumnLabel(l, column, audiobooks: true),
                  (column) => change(
                    (s) => column == null
                        ? s.copyWith(clearBookSort: true)
                        : s.copyWith(bookSortColumn: column),
                  ),
                ),
                toggle(
                  l.mediaLibraryPrefsAscending,
                  current.bookSortAscending,
                  (on) => change((s) => s.copyWith(bookSortAscending: on)),
                ),
              ],
            ),
            section(
              l.mediaLibraryPrefsListened,
              Icons.check_circle_outline,
              [
                toggle(
                  l.mlHideListened,
                  current.hideListened,
                  (on) => change((s) => s.copyWith(hideListened: on)),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
