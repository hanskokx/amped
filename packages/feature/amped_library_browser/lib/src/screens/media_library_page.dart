import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter/foundation.dart" show ValueListenable;
import "package:material_ui/material_ui.dart";

import "../classes/library_view_settings.dart";
import "../generated/library_browser_localizations.dart";
import "library_view.dart";
import "panel_look_row.dart";

/// The Media Library page of the Preferences dialog.
const PreferencesPage mediaLibraryPage = PreferencesPage("mediaLibrary");

/// The Media Library page's groups: how the library sorts and filters each
/// kind of content. The library remembers what is picked in them, and what
/// is picked changes that, the library taking it up at once. The videos
/// group is desktop-only: a phone has no video library to filter.
List<PreferenceGroup> mediaLibraryPreferences({
  required LibraryViewSettings Function() settings,
  required void Function(
    LibraryViewSettings Function(LibraryViewSettings settings) edit,
  )
  onChange,
  required AppLocalizations localizations,
  required PreferencePlatform platform,
}) {
  final l = localizations;
  // Some labels live in the feature's own strings, apart from the shared
  // preferences ones; the groups contract hands us the app's receiver, so
  // the feature's is found by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  final current = settings();
  void change(
    LibraryViewSettings Function(LibraryViewSettings settings) edit,
  ) => onChange(edit);

  String videoSort(VideoSort sort) => switch (sort) {
    VideoSort.name => l10n.mlVideoSortName,
    VideoSort.watched => l10n.mlVideoSortWatched,
    VideoSort.aired => l10n.mlVideoSortAired,
    VideoSort.added => l10n.mlVideoSortAdded,
  };
  String videoFilter(VideoFilter filter) => switch (filter) {
    VideoFilter.all => l10n.mlVideoFilterAll,
    VideoFilter.watching => l10n.mlVideoFilterInProgress,
    VideoFilter.unwatched => l10n.mlVideoFilterUnwatched,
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

  return [
    PreferenceGroup(
      id: "names",
      title: l10n.mediaLibraryPrefsNames,
      icon: Icons.label_outline,
      items: [
        PreferenceToggle(
          id: "ignoreArticles",
          label: l10n.mediaLibraryPrefsIgnoreArticles,
          subtitle: l10n.mediaLibraryPrefsIgnoreArticlesHint,
          icon: Icons.sort_by_alpha,
          value: current.ignoreArticles,
          onChanged: (on) => change((s) => s.copyWith(ignoreArticles: on)),
        ),
        if (current.ignoreArticles)
          PreferenceToggle(
            id: "articlesAtEnd",
            label: l10n.mediaLibraryPrefsArticlesAtEnd,
            subtitle: l10n.mediaLibraryPrefsArticlesAtEndHint,
            icon: Icons.swap_horiz,
            indented: true,
            value: current.articlesAtEnd,
            onChanged: (on) => change((s) => s.copyWith(articlesAtEnd: on)),
          ),
      ],
    ),
    if (platform == PreferencePlatform.desktop)
      PreferenceGroup(
        id: "videos",
        title: l10n.mediaLibraryPrefsVideos,
        icon: Icons.movie_outlined,
        items: [
          PreferenceSelect<VideoSort>(
            id: "videoSort",
            label: l10n.mediaLibraryPrefsSortBy,
            value: current.videoSort,
            values: VideoSort.values,
            labelOf: videoSort,
            onChanged: (sort) => change((s) => s.copyWith(videoSort: sort)),
          ),
          PreferenceSelect<VideoFilter>(
            id: "videoFilter",
            label: l10n.mediaLibraryPrefsShow,
            value: current.videoFilter,
            values: VideoFilter.values,
            labelOf: videoFilter,
            onChanged: (filter) =>
                change((s) => s.copyWith(videoFilter: filter)),
          ),
          PreferenceToggle(
            id: "hideWatched",
            label: l10n.mlHideWatched,
            icon: Icons.visibility_off,
            value: current.hideWatched,
            onChanged: (on) => change((s) => s.copyWith(hideWatched: on)),
          ),
        ],
      ),
    PreferenceGroup(
      id: "music",
      title: l10n.mediaLibraryPrefsMusic,
      icon: Icons.music_note_outlined,
      items: [
        PreferenceToggle(
          id: "parseCollaborators",
          label: l10n.mediaLibraryPrefsParseCollaborators,
          subtitle: l10n.mediaLibraryPrefsParseCollaboratorsHint,
          icon: Icons.group,
          value: current.parseCollaborators,
          onChanged: (on) {
            change((s) => s.copyWith(parseCollaborators: on));
            // The library may not be open to pass it on.
            ArtistCheck.shared?.enabled = on && current.verifyArtists;
          },
        ),
        if (current.parseCollaborators)
          PreferenceToggle(
            id: "splitAmpersands",
            label: l10n.mediaLibraryPrefsSplitAmpersands,
            subtitle: l10n.mediaLibraryPrefsSplitAmpersandsHint,
            icon: Icons.text_fields,
            indented: true,
            value: current.splitAmpersands,
            onChanged: (on) => change((s) => s.copyWith(splitAmpersands: on)),
          ),
        if (current.parseCollaborators)
          PreferenceToggle(
            id: "verifyArtists",
            label: l10n.mediaLibraryPrefsVerifyArtists,
            subtitle: switch (ArtistCheck.shared) {
              ArtistCheck(running: true, :final checked, :final total) =>
                l10n.mediaLibraryPrefsVerifyArtistsProgress(checked, total),
              _ => l10n.mediaLibraryPrefsVerifyArtistsHint,
            },
            icon: Icons.travel_explore,
            indented: true,
            value: current.verifyArtists,
            onChanged: (on) {
              change((s) => s.copyWith(verifyArtists: on));
              // The library may not be open to pass it on.
              ArtistCheck.shared?.enabled = on;
            },
          ),
        if (current.parseCollaborators)
          PreferenceToggle(
            id: "hideGuestArtists",
            label: l10n.mediaLibraryPrefsHideGuestArtists,
            subtitle: l10n.mediaLibraryPrefsHideGuestArtistsHint,
            icon: Icons.person_off_outlined,
            indented: true,
            value: current.hideGuestArtists,
            onChanged: (on) => change((s) => s.copyWith(hideGuestArtists: on)),
          ),
        PreferenceToggle(
          id: "albumArtwork",
          label: l10n.mediaLibraryPrefsAlbumArtwork,
          subtitle: l10n.mediaLibraryPrefsAlbumArtworkHint,
          icon: Icons.image_outlined,
          value: current.albumArtwork,
          onChanged: (on) => change((s) => s.copyWith(albumArtwork: on)),
        ),
        PreferenceSelect<LibraryColumn?>(
          id: "musicSort",
          ascending: current.musicSortAscending,
          ascendingLabel: l10n.mediaLibraryPrefsAscending,
          descendingLabel: l10n.mediaLibraryPrefsDescending,
          onAscending: (on) =>
              change((s) => s.copyWith(musicSortAscending: on)),
          label: l10n.mediaLibraryPrefsSortBy,
          value: current.musicSortColumn,
          values: musicSorts,
          labelOf: (column) => column == null
              ? l10n.mediaLibraryPrefsAsLibrary
              : libraryColumnLabel(l, column, music: true),
          onChanged: (column) => change(
            (s) => column == null
                ? s.copyWith(clearMusicSort: true)
                : s.copyWith(musicSortColumn: column),
          ),
        ),
      ],
    ),
    PreferenceGroup(
      id: "audiobooksAndPodcasts",
      title: l10n.audiobooksAndPodcasts,
      icon: Icons.headphones_outlined,
      items: [
        PreferenceToggle(
          id: "podcastArtwork",
          label: l10n.mediaLibraryPrefsPodcastArtwork,
          subtitle: l10n.mediaLibraryPrefsPodcastArtworkHint,
          icon: Icons.image_outlined,
          value: current.podcastArtwork,
          onChanged: (on) => change((s) => s.copyWith(podcastArtwork: on)),
        ),
        PreferenceSelect<LibraryColumn>(
          id: "episodeSort",
          ascending: current.sortAscending,
          ascendingLabel: l10n.mediaLibraryPrefsAscending,
          descendingLabel: l10n.mediaLibraryPrefsDescending,
          onAscending: (on) => change((s) => s.copyWith(sortAscending: on)),
          label: l10n.mediaLibraryPrefsSortPodcasts,
          value: episodeSorts.contains(current.sortColumn)
              ? current.sortColumn
              : LibraryColumn.published,
          values: episodeSorts,
          labelOf: (column) => libraryColumnLabel(l, column),
          onChanged: (column) => change((s) => s.copyWith(sortColumn: column)),
        ),
        PreferenceToggle(
          id: "bookArtwork",
          label: l10n.mediaLibraryPrefsBookArtwork,
          subtitle: l10n.mediaLibraryPrefsBookArtworkHint,
          icon: Icons.image_outlined,
          value: current.bookArtwork,
          onChanged: (on) => change((s) => s.copyWith(bookArtwork: on)),
        ),
        PreferenceSelect<LibraryColumn?>(
          id: "bookSort",
          ascending: current.bookSortAscending,
          ascendingLabel: l10n.mediaLibraryPrefsAscending,
          descendingLabel: l10n.mediaLibraryPrefsDescending,
          onAscending: (on) => change((s) => s.copyWith(bookSortAscending: on)),
          label: l10n.mediaLibraryPrefsSortAudiobooks,
          value: bookSorts.contains(current.bookSortColumn)
              ? current.bookSortColumn
              : null,
          values: bookSorts,
          labelOf: (column) => column == null
              ? l10n.mediaLibraryPrefsBookDefault
              : libraryColumnLabel(l, column, audiobooks: true),
          onChanged: (column) => change(
            (s) => column == null
                ? s.copyWith(clearBookSort: true)
                : s.copyWith(bookSortColumn: column),
          ),
        ),
        PreferenceToggle(
          id: "hideListened",
          label: l10n.mlHideListened,
          icon: Icons.done_all,
          value: current.hideListened,
          onChanged: (on) => change((s) => s.copyWith(hideListened: on)),
        ),
      ],
    ),
    if (platform == PreferencePlatform.desktop)
      PreferenceGroup(
        id: "covers",
        title: l10n.mediaLibraryPrefsCovers,
        hint: l10n.mediaLibraryPrefsCoversHint,
        icon: Icons.grid_view,
        items: [
          for (final (key, label, icon) in [
            (PanelKeys.movies, l10n.mediaLibraryPrefsPanelMovies, Icons.movie),
            (PanelKeys.shows, l10n.mediaLibraryPrefsPanelShows, Icons.tv),
            (
              PanelKeys.seasons,
              l10n.mediaLibraryPrefsPanelSeasons,
              Icons.video_library_outlined,
            ),
            (
              PanelKeys.episodes,
              l10n.mediaLibraryPrefsPanelEpisodes,
              Icons.live_tv,
            ),
            (
              PanelKeys.musicArtists,
              l10n.mediaLibraryPrefsPanelArtists,
              Icons.person,
            ),
            (
              PanelKeys.musicAlbums,
              l10n.mediaLibraryPrefsPanelAlbums,
              Icons.album,
            ),
            (
              PanelKeys.podcasts,
              l10n.mediaLibraryPrefsPanelPodcasts,
              Icons.podcasts,
            ),
            (
              PanelKeys.bookAuthors,
              l10n.mediaLibraryPrefsPanelBookAuthors,
              Icons.person_outline,
            ),
            (
              PanelKeys.bookSeries,
              l10n.mediaLibraryPrefsPanelBookSeries,
              Icons.collections_bookmark_outlined,
            ),
            (
              PanelKeys.books,
              l10n.mediaLibraryPrefsPanelBooks,
              Icons.menu_book,
            ),
          ])
            PreferenceCustom(
              id: "panelLook.$key",
              label: label,
              builder: (context) => PanelLookRow(
                panel: key,
                label: label,
                icon: icon,
                value: current.lookOf(key),
                nameOf: (look) => switch (look) {
                  PanelLook.list => l10n.mediaLibraryPrefsLookList,
                  PanelLook.listCovers => l10n.mediaLibraryPrefsLookListCovers,
                  PanelLook.covers => l10n.mediaLibraryPrefsLookCovers,
                },
                onChanged: (look) => change((s) => s.withPanelLook(key, look)),
              ),
            ),
        ],
      ),
  ];
}

/// The Media Library page as the Preferences dialog lists it.
PreferencesPageSpec mediaLibraryPageSpec({
  required ValueListenable<int> changes,
  required LibraryViewSettings Function() settings,
  required void Function(
    LibraryViewSettings Function(LibraryViewSettings current) change,
  )
  onChange,
  PreferencePlatform platform = PreferencePlatform.desktop,
}) => PreferencesPageSpec(
  page: mediaLibraryPage,
  title: (localizations) => lookupLibraryBrowserLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).mediaLibraryPreferences,
  icon: Icons.library_music_outlined,
  builder: (context, {required active}) => MediaLibraryPage(
    changes: changes,
    settings: settings,
    onChange: onChange,
    platform: platform,
  ),
);

/// Preferences > Media Library: how the library sorts and filters what it
/// lists. The library remembers what is picked in it, and what is picked here
/// changes that, the library taking it up at once.
class MediaLibraryPage extends StatelessWidget {
  const MediaLibraryPage({
    required this.changes,
    required this.settings,
    required this.onChange,
    this.platform = PreferencePlatform.desktop,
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

  /// Which platform's groups the page shows; the videos group is desktop's.
  final PreferencePlatform platform;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // The check tells how far it is.
    listenable: Listenable.merge([changes, ArtistCheck.shared]),
    builder: (context, _) {
      final localizations = AppLocalizations.of(context);
      final l10n = lookupLibraryBrowserLocalizations(
        Locale(localizations.localeName.split("_").first),
      );
      return PreferencesGroupsPage(
        icon: Icons.library_music_outlined,
        title: l10n.mediaLibraryPreferences,
        hint: localizations.mediaLibraryPrefsHint,
        groups: mediaLibraryPreferences(
          settings: settings,
          onChange: onChange,
          localizations: localizations,
          platform: platform,
        ),
      );
    },
  );
}
