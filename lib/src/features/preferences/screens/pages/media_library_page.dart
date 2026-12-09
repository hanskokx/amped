import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";
import "../../../../app/content_width.dart";
import "../../../../library/library_view.dart";
import "../../../../library/library_view_settings.dart";

/// Preferences > Media Library: how the library sorts and filters what it
/// lists. The library remembers what is picked in it, and what is picked here
/// changes that, the library taking it up at once.
class MediaLibraryPage extends StatelessWidget {
  const MediaLibraryPage({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: shell.libraryPreferencesChanged,
    builder: (context, _, _) {
      final l = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final settings = shell.libraryViewSettings;
      void change(
        LibraryViewSettings Function(LibraryViewSettings settings) edit,
      ) => shell.changeLibraryViewSettings(edit);

      Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Text(text, style: theme.textTheme.titleSmall),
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
              onChanged: (picked) {
                if (picked != null) onChanged(picked);
              },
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
        padding: const EdgeInsets.all(12),
        builder: (padding) => ListView(
          padding: padding,
          children: [
            Text(l.mediaLibraryPreferences, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l.mediaLibraryPrefsHint, style: theme.textTheme.bodySmall),
            heading(l.mediaLibraryPrefsVideos),
            choice(
              l.mediaLibraryPrefsSortBy,
              settings.videoSort,
              VideoSort.values,
              videoSort,
              (sort) => change((s) => s.copyWith(videoSort: sort)),
            ),
            choice(
              l.mediaLibraryPrefsShow,
              settings.videoFilter,
              VideoFilter.values,
              videoFilter,
              (filter) => change((s) => s.copyWith(videoFilter: filter)),
            ),
            toggle(
              l.mlHideWatched,
              settings.hideWatched,
              (on) => change((s) => s.copyWith(hideWatched: on)),
            ),
            heading(l.mediaLibraryPrefsMusic),
            choice<LibraryColumn?>(
              l.mediaLibraryPrefsSortBy,
              settings.musicSortColumn,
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
              settings.musicSortAscending,
              (on) => change((s) => s.copyWith(musicSortAscending: on)),
            ),
            heading(l.mediaLibraryPrefsPodcasts),
            choice(
              l.mediaLibraryPrefsSortBy,
              episodeSorts.contains(settings.sortColumn)
                  ? settings.sortColumn
                  : LibraryColumn.published,
              episodeSorts,
              (column) => libraryColumnLabel(l, column),
              (column) => change((s) => s.copyWith(sortColumn: column)),
            ),
            toggle(
              l.mediaLibraryPrefsAscending,
              settings.sortAscending,
              (on) => change((s) => s.copyWith(sortAscending: on)),
            ),
            heading(l.mediaLibraryPrefsAudiobooks),
            choice<LibraryColumn?>(
              l.mediaLibraryPrefsSortBy,
              bookSorts.contains(settings.bookSortColumn)
                  ? settings.bookSortColumn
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
              settings.bookSortAscending,
              (on) => change((s) => s.copyWith(bookSortAscending: on)),
            ),
            heading(l.mediaLibraryPrefsListened),
            toggle(
              l.mlHideListened,
              settings.hideListened,
              (on) => change((s) => s.copyWith(hideListened: on)),
            ),
          ],
        ),
      );
    },
  );
}
