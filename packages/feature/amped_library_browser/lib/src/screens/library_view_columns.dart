import "package:amped_library/amped_library.dart";

import "../generated/library_browser_localizations.dart";
import "library_view_tracks.dart";

/// How the Media Library lays out music: the artists, their albums and the
/// tracks as panels to drill down through, the artists and albums in one list
/// beside the tracks, in two panels above the tracks, the tracks alone, or —
/// for movies only — the grid of covers with no panels.
enum MusicLayout { drill, browser, split, tracks, covers, coversOnly }

/// How one panel of the Media Library shows what it lists: as a plain list,
/// as a list with a cover before each row, or as a grid of covers in place
/// of the list.
enum PanelLook { list, listCovers, covers }

/// The panels whose [PanelLook] can be chosen, by the key it is kept under.
abstract final class PanelKeys {
  static const String musicArtists = "music.artists";
  static const String musicAlbums = "music.albums";
  static const String shows = "shows.shows";
  static const String seasons = "shows.seasons";
  static const String episodes = "shows.episodes";
  static const String movies = "movies.movies";
  static const String podcasts = "podcasts.list";
  static const String bookAuthors = "books.authors";
  static const String bookSeries = "books.series";
  static const String books = "books.books";

  /// The track tables of music, audiobooks and podcasts. They have no look to
  /// choose: their pictures follow the artwork switch of their kind.
  static const String musicTracks = "music.tracks";
  static const String bookParts = "books.parts";
  static const String podcastEpisodes = "podcasts.episodes";

  /// The tracks of a saved or server playlist. Their pictures show unless
  /// hidden.
  static const String playlistTracks = "playlists.tracks";

  /// Every panel with a choice, in the order the preferences list them.
  static const List<String> all = [
    movies,
    shows,
    seasons,
    episodes,
    musicArtists,
    musicAlbums,
    podcasts,
    bookAuthors,
    bookSeries,
    books,
  ];
}

/// How movies and shows are ordered: by name, or the most recent first by
/// when they were last watched, came out or were added.
enum VideoSort { name, watched, aired, added }

/// Which movies and shows are listed: all, those started but not finished
/// (a movie in progress, a show with episodes watched and still to watch),
/// or those with something not watched yet.
enum VideoFilter { all, watching, unwatched }

DateTime? videoDate(TrackTags track, VideoSort sort) => switch (sort) {
  VideoSort.name => null,
  VideoSort.watched => track.lastWatched,
  VideoSort.aired => track.published,
  VideoSort.added => track.added,
};

/// The latest of each show's episodes' dates by [sort], by show.
Map<String, DateTime?> datesOfShows(List<TrackTags> tracks, VideoSort sort) {
  final dates = <String, DateTime?>{};
  for (final track in tracks) {
    final name = track.artist;
    final date = videoDate(track, sort);
    if (name == null) continue;
    final was = dates[name];
    dates[name] = was == null || (date != null && date.isAfter(was))
        ? date
        : was;
  }
  return dates;
}

/// How many of [tracks] are not watched, by what [key] says of each (those
/// [only] lets through).
Map<String, int> unwatchedSpecs(
  List<TrackTags> tracks,
  String? Function(TrackTags track) key, {
  bool Function(TrackTags track)? only,
}) {
  final counts = <String, int>{};
  for (final track in tracks) {
    final name = key(track);
    if (name == null || !(only?.call(track) ?? true)) continue;
    counts[name] = (counts[name] ?? 0) + ((track.progress ?? 0) < 1 ? 1 : 0);
  }
  return counts;
}

/// [tracks] without the movies, or the shows, [filter] leaves out.
List<TrackTags> filterVideos(
  List<TrackTags> tracks,
  VideoFilter filter, {
  required bool shows,
}) {
  if (filter == VideoFilter.all) return tracks;
  bool started(TrackTags t) => (t.progress ?? 0) > 0;
  bool pending(TrackTags t) => (t.progress ?? 0) < 1;
  if (!shows) {
    return [
      for (final t in tracks)
        if (filter == VideoFilter.watching
            ? started(t) && pending(t)
            : pending(t))
          t,
    ];
  }
  final byShow = <String?, List<TrackTags>>{};
  for (final t in tracks) {
    (byShow[t.artist] ??= []).add(t);
  }
  bool keep(List<TrackTags> episodes) => filter == VideoFilter.watching
      ? episodes.any(started) && episodes.any(pending)
      : episodes.any(pending);
  return [
    for (final t in tracks)
      if (keep(byShow[t.artist]!)) t,
  ];
}

/// The name [sort] goes by in the library's lists, menus and sheets.
String videoSortLabel(LibraryBrowserLocalizations l10n, VideoSort sort) =>
    switch (sort) {
      VideoSort.name => l10n.mlVideoSortName,
      VideoSort.watched => l10n.mlVideoSortWatched,
      VideoSort.aired => l10n.mlVideoSortAired,
      VideoSort.added => l10n.mlVideoSortAdded,
    };

/// The name [filter] goes by in the library's lists, menus and sheets: what
/// is being watched is "Watching" of the shows, and "In progress" of the
/// movies and the videos.
String videoFilterLabel(
  LibraryBrowserLocalizations l10n,
  VideoFilter filter, {
  required bool shows,
}) => switch (filter) {
  VideoFilter.all => l10n.mlVideoFilterAll,
  VideoFilter.watching =>
    shows ? l10n.mlVideoFilterWatching : l10n.mlVideoFilterInProgress,
  VideoFilter.unwatched => l10n.mlVideoFilterUnwatched,
};

/// How thick the lines of the dividers between panels are.
const double dividerLine = 2;

/// The columns of the track lists: a podcast's episodes show [podcast], the
/// tracks of music [music]. [album] is the podcast of an episode.
enum LibraryColumn {
  number,
  album,
  title,
  published,
  length,
  progress,
  artist,
  genre,
  showName,
  season,
  episode,
  year,
  aired,
  added,
  lastWatched,
  rating;

  /// The columns of the episodes of a podcast, in their usual order.
  static const podcast = [
    number,
    album,
    title,
    published,
    length,
    progress,
    rating,
  ];

  /// The columns of music, in their usual order.
  static const music = [artist, album, number, title, length, genre, rating];

  /// The columns of movies.
  static const movies = [title, year, length, progress, added, genre, rating];

  /// The columns of the episodes of TV shows.
  static const shows = [
    showName,
    season,
    episode,
    title,
    aired,
    length,
    progress,
    rating,
  ];

  /// The columns of the parts of audiobooks: the book first, so that the
  /// parts of a book are listed together.
  static const book = [album, number, title, length, progress, rating];

  /// How wide the column is; the title takes what the others leave.
  double? get width => switch (this) {
    number => numberWidth,
    album => podcastWidth,
    title => null,
    published => publishedTimeWidth,
    length => lengthWidth,
    progress => progressWidth,
    artist => podcastWidth,
    genre => genreWidth,
    showName => podcastWidth,
    season => numberWidth + 20,
    episode => numberWidth + 20,
    year => numberWidth + 12,
    aired => publishedTimeWidth,
    added => publishedWidth,
    lastWatched => publishedWidth,
    rating => ratingWidth,
  };

  /// [tracks] grouped by book (by title) and in the order of the parts of
  /// each.
  static List<TrackTags> sortedByBook(
    List<TrackTags> tracks, {
    List<String> articles = const [],
  }) => [...tracks]
    ..sort((a, b) {
      final book = MediaLibrary.sortKey(a.album, articles).compareTo(
        MediaLibrary.sortKey(b.album, articles),
      );
      return book != 0
          ? book
          : (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
    });

  /// [tracks] ordered by this column; ties and missing values keep the
  /// order of the podcast's episodes, and missing values go last. The
  /// stars of a track are [ratingOf] it, or what its server said.
  static List<TrackTags> sorted(
    List<TrackTags> tracks,
    LibraryColumn column,
    bool ascending, {
    int Function(TrackTags track)? ratingOf,
    List<String> articles = const [],
  }) {
    int compare(TrackTags a, TrackTags b) {
      Comparable<Object>? key(TrackTags t) => switch (column) {
        number => t.trackNumber,
        album => MediaLibrary.sortKey(t.album, articles),
        title => MediaLibrary.sortKey(t.title, articles),
        published => t.published,
        length => t.duration,
        progress => t.progress,
        artist => MediaLibrary.sortKey(t.artist, articles),
        genre => t.genres.isEmpty ? null : t.genres.first.toLowerCase(),
        showName => MediaLibrary.sortKey(t.artist, articles),
        season => t.discNumber,
        episode => t.trackNumber,
        year => t.year,
        aired => t.published,
        added => t.added,
        lastWatched => t.lastWatched,
        // Not rated is a missing value.
        rating => switch (ratingOf?.call(t) ?? t.rating) {
          final int stars when stars > 0 => stars,
          _ => null,
        },
      };
      final x = key(a);
      final y = key(b);
      if (x == null && y == null) return 0;
      // Missing values go last whichever way the list is sorted.
      if (x == null) return ascending ? 1 : -1;
      if (y == null) return ascending ? -1 : 1;
      return x.compareTo(y);
    }

    final result = [...tracks]
      ..sort(ascending ? compare : (a, b) => compare(b, a));
    return result;
  }
}

/// How many episodes each podcast of [tracks] has, and how many of them are
/// not played (not heard as far as [completion] says).
Map<String, ({int total, int unplayed})> episodeCountsOf(
  Iterable<TrackTags> tracks,
  PodcastCompletion completion,
) {
  final counts = <String, ({int total, int unplayed})>{};
  for (final track in tracks) {
    final album = track.album;
    if (album == null) continue;
    final was = counts[album] ?? (total: 0, unplayed: 0);
    counts[album] = (
      total: was.total + 1,
      unplayed:
          was.unplayed +
          (completion.isCompletedAt(track.progress ?? 0, track.duration)
              ? 0
              : 1),
    );
  }
  return counts;
}
