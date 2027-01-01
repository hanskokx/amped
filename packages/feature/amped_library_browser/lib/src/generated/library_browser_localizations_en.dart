// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'library_browser_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LibraryBrowserLocalizationsEn extends LibraryBrowserLocalizations {
  LibraryBrowserLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get skinBrowserRetry => 'Retry';

  @override
  String get mlNewPlaylist => 'New playlist';

  @override
  String get mlImportPlaylist => 'Import playlist from file...';

  @override
  String get mlExportPlaylist => 'Export playlist...';

  @override
  String get mlAddMedia => 'Add media to Library...';

  @override
  String get mlAddPlaylist => 'Add current playlist to Library';

  @override
  String get mlSearch => 'Search';

  @override
  String get mlEnqueue => 'Enqueue';

  @override
  String get mlEnqueueAll => 'Enqueue All';

  @override
  String get mlEnqueueSelected => 'Enqueue Selected';

  @override
  String get mlPlayAll => 'Play All';

  @override
  String get mlPlaySelected => 'Play Selected';

  @override
  String get mlCancelPrompt => 'Press again to cancel';

  @override
  String get mlAddMediaButton => 'Add media...';

  @override
  String get mlAllAlbums => 'All Albums';

  @override
  String get mlAllPodcasts => 'All Podcasts';

  @override
  String get mlSectionAudiobooks => 'Audiobooks';

  @override
  String mlAllWithCount(String count) {
    return 'All ($count)';
  }

  @override
  String get mlHideWatched => 'Hide watched';

  @override
  String get mlHideWatchedTip =>
      'Leave out movies and episodes that were watched, and the seasons and shows made of them';

  @override
  String get mlVideoThumbnails => 'Video thumbnails';

  @override
  String get mlHideListened => 'Hide listened to';

  @override
  String get mlHideListenedTip =>
      'Leave out episodes and parts that were listened to, and the podcasts and books made of them';

  @override
  String get mlCoverSize => 'Cover size';

  @override
  String get mlLayoutCovers => 'Artist and album covers beside the tracks';

  @override
  String get mlLayoutBooksList => 'Books beside the parts';

  @override
  String get mlLayoutBooksSplit =>
      'Author, series and book panels above the parts';

  @override
  String get mlLayoutPodcastsList => 'Podcasts beside the episodes';

  @override
  String get mlLayoutShowsList => 'Shows and seasons beside the episodes';

  @override
  String get mlLayoutShowsSplit => 'Show and season panels above the episodes';

  @override
  String get mlLayoutMovies => 'Movies only';

  @override
  String get mlLayoutMovieCategories =>
      'Category and playlist panels above the movies';

  @override
  String get mlColumnAired => 'Aired';

  @override
  String get mlColumnAdded => 'Added';

  @override
  String get mlColumnLastWatched => 'Last watched';

  @override
  String get mlVideoSortName => 'Name';

  @override
  String get mlVideoSortWatched => 'Recently watched';

  @override
  String get mlVideoSortAired => 'Recently aired';

  @override
  String get mlVideoSortAdded => 'Recently added';

  @override
  String get mlVideoSortTip => 'Order by (click for the next)';

  @override
  String get mlVideoFilterAll => 'All';

  @override
  String get mlVideoFilterWatching => 'Watching';

  @override
  String get mlVideoFilterInProgress => 'In progress';

  @override
  String get mlVideoFilterUnwatched => 'Unwatched';

  @override
  String get mlVideoFilterTip => 'Show (click for the next)';

  @override
  String get mlColumnCategory => 'Category';

  @override
  String get mlColumnPlaylist => 'Playlist';

  @override
  String get mlColumnMovies => 'Movies';

  @override
  String mlCategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String mlPlaylistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count playlists',
      one: '1 playlist',
    );
    return '$_temp0';
  }

  @override
  String get mlLayoutBookCovers => 'Book covers above the parts';

  @override
  String get mlLayoutPodcastCovers => 'Podcast covers above the episodes';

  @override
  String get mlLayoutMovieCovers =>
      'Category and playlist panels above the movie covers';

  @override
  String get mlLayoutMovieCoversOnly => 'Movie covers only';

  @override
  String get mlLayoutShowCovers => 'Covers of the shows, seasons and episodes';

  @override
  String get mlLayoutEpisodes => 'Episodes only';

  @override
  String get mlLayoutDrill => 'Artists, then albums, then tracks';

  @override
  String get mlColumnBooks => 'Books';

  @override
  String get mlColumnParts => 'Parts';

  @override
  String mlAuthorCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count authors',
      one: '1 author',
    );
    return '$_temp0';
  }

  @override
  String mlSeriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count series',
      one: '1 series',
    );
    return '$_temp0';
  }

  @override
  String mlBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String get mlColumnPodcast => 'Podcast';

  @override
  String get mlColumnEpisode => 'Episode';

  @override
  String get audiobooksAndPodcasts => 'Audiobooks and Podcasts';

  @override
  String get mlSectionStatistics => 'Statistics';

  @override
  String get mlSectionDiscs => 'Discs';

  @override
  String get mlSectionRadio => 'Radio';

  @override
  String get mlStatsMostPlayedVideos => 'Most played videos';

  @override
  String get mlStatsMostPlayedPodcasts => 'Most played podcasts';

  @override
  String get mlStatsRecentlyPlayed => 'Recently played';

  @override
  String get mlColumnPosition => 'Position';

  @override
  String get mlColumnNote => 'Note';

  @override
  String mlBookmarkCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '1 bookmark',
    );
    return '$_temp0';
  }

  @override
  String get mlStatsNothingPlayed => 'Nothing played yet.';

  @override
  String mlStatsPlays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plays',
      one: '1 play',
    );
    return '$_temp0';
  }

  @override
  String get mlSavePlaylistRow => 'Save current playlist...';

  @override
  String get mlSaveCopy => 'Save a copy';

  @override
  String get mlNewPlaylistShort => 'New';

  @override
  String get mlSavePlaylistShort => 'Save queue';

  @override
  String get mlImportPlaylistShort => 'Import';

  @override
  String get mlImportPlaylistRow => 'Import playlist...';

  @override
  String get mlMenuExportPlaylist => 'Export...';

  @override
  String get mlSavePlaylistButton => 'Save current playlist';

  @override
  String get mlSectionLocal => 'Library';

  @override
  String get mlSectionVideos => 'Videos';

  @override
  String get mlColumnShow => 'Show';

  @override
  String get mlColumnSeason => 'Season';

  @override
  String get mlColumnSeasons => 'Seasons';

  @override
  String get mlColumnEpisodes => 'Episodes';

  @override
  String mlShowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shows',
      one: '1 show',
    );
    return '$_temp0';
  }

  @override
  String mlSeasonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seasons',
      one: '1 season',
    );
    return '$_temp0';
  }

  @override
  String get mlSectionRemote => 'Remote';

  @override
  String get mlSectionPodcasts => 'Podcasts';

  @override
  String get mlSectionNoSources => 'None added';

  @override
  String get mlSourceSignInAgain => 'Sign in again';

  @override
  String get mlSourceFix => 'Fix...';

  @override
  String mlSourceOffline(String name) {
    return 'Can\'t reach $name';
  }

  @override
  String get mlSourceConnecting => 'Connecting...';

  @override
  String get mlSourceUnavailable => 'This source can\'t be browsed yet.';

  @override
  String mlScanning(int count, String dots) {
    return 'Scanning$dots $count files';
  }

  @override
  String mlMenuRemove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove items from Library',
      one: 'Remove item from Library',
    );
    return '$_temp0';
  }

  @override
  String get mlMenuRenameBookmark => 'Rename...';

  @override
  String get mlMenuEditNote => 'Edit note...';

  @override
  String get mlMenuMoveToFolder => 'Move to folder';

  @override
  String get mlMenuNewFolder => 'New folder...';

  @override
  String get mlMenuNoFolder => 'None';

  @override
  String get mlMenuRemoveBookmark => 'Remove';

  @override
  String get mlMenuRenameFolder => 'Rename...';

  @override
  String get mlMenuDeleteFolder => 'Delete';

  @override
  String mlMenuBookmark(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bookmark items',
      one: 'Bookmark item',
    );
    return '$_temp0';
  }

  @override
  String mlMenuExplore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Explore items folders',
      one: 'Explore item folder',
    );
    return '$_temp0';
  }

  @override
  String mlMenuEditMetadata(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Edit metadata for items...',
      one: 'Edit metadata for item...',
    );
    return '$_temp0';
  }

  @override
  String mlMenuFileInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View file info for items...',
      one: 'View file info...',
    );
    return '$_temp0';
  }

  @override
  String mlArtistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artists',
      one: '1 artist',
    );
    return '$_temp0';
  }

  @override
  String mlAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String get mlOpenLibrary => 'Open Media Library';

  @override
  String get mlCloseLibrary => 'Close Media Library';

  @override
  String get mlTouchClearSearch => 'Clear search';

  @override
  String get mlTouchView => 'View';

  @override
  String get mlTouchViewFilters => 'Filters';

  @override
  String mlDetailsPage(int index, int count) {
    return '$index of $count';
  }

  @override
  String get mlPlaylistAddShort => 'Add';

  @override
  String get mlPlaylistRemoveShort => 'Remove';

  @override
  String mlPlaylistPickTitle(String name) {
    return 'Add to $name';
  }

  @override
  String mlPlaylistPickAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count tracks',
      one: 'Add 1 track',
      zero: 'Add',
    );
    return '$_temp0';
  }

  @override
  String get mlPlaylistPickQueue => 'From the player\'s queue';

  @override
  String get mlPlaylistPickInPlaylist => 'In playlist';

  @override
  String get mlPlaylistPickShown => 'Pick shown';

  @override
  String get mlPlaylistPickNone => 'No tracks to pick from.';

  @override
  String get mediaLibraryPrefsVideos => 'Movies and TV shows';

  @override
  String get mediaLibraryPrefsCovers => 'Covers in panels';

  @override
  String get mediaLibraryPrefsCoversHint =>
      'Choose for each panel whether it is a list, a list with a cover before each row, or a grid of covers.';

  @override
  String get mediaLibraryPrefsPanelMovies => 'Movies';

  @override
  String get mediaLibraryPrefsPanelShows => 'TV shows';

  @override
  String get mediaLibraryPrefsPanelSeasons => 'Seasons';

  @override
  String get mediaLibraryPrefsPanelEpisodes => 'Episodes';

  @override
  String get mediaLibraryPrefsPanelArtists => 'Music artists';

  @override
  String get mediaLibraryPrefsPanelAlbums => 'Music albums';

  @override
  String get mediaLibraryPrefsPanelPodcasts => 'Podcasts';

  @override
  String get mediaLibraryPrefsPanelBookAuthors => 'Audiobook authors';

  @override
  String get mediaLibraryPrefsPanelBookSeries => 'Audiobook series';

  @override
  String get mediaLibraryPrefsPanelBooks => 'Audiobooks';

  @override
  String get mediaLibraryPrefsLookList => 'List';

  @override
  String get mediaLibraryPrefsLookListCovers => 'List with covers';

  @override
  String get mediaLibraryPrefsLookCovers => 'Covers only';

  @override
  String get mediaLibraryPrefsMusic => 'Music';

  @override
  String get mediaLibraryPrefsParseCollaborators => 'Parse collaborators';

  @override
  String get mediaLibraryPrefsAlbumArtwork => 'Show music artwork in lists';

  @override
  String get mediaLibraryPrefsAlbumArtworkHint =>
      'A small picture before each item';

  @override
  String get mediaLibraryPrefsPodcastArtwork => 'Show podcast artwork in lists';

  @override
  String get mediaLibraryPrefsPodcastArtworkHint =>
      'A small picture before each item';

  @override
  String get mediaLibraryPrefsBookArtwork => 'Show audiobook artwork in lists';

  @override
  String get mediaLibraryPrefsBookArtworkHint =>
      'A small picture before each item';

  @override
  String get mediaLibraryPrefsNames => 'Names';

  @override
  String get mediaLibraryPrefsIgnoreArticles =>
      'Ignore leading articles when sorting';

  @override
  String get mediaLibraryPrefsIgnoreArticlesHint =>
      'Names are shown unchanged; only the sort order skips \"The\", \"A\" and \"An\".';

  @override
  String get mediaLibraryPrefsArticlesAtEnd => 'Show articles at the end';

  @override
  String get mediaLibraryPrefsArticlesAtEndHint =>
      'Lists \"The XX\" as \"XX, The\" wherever names are listed.';

  @override
  String get mediaLibrarySortArticles => 'the, a, an';

  @override
  String get mediaLibraryPrefsSplitAmpersands => 'Split on &';

  @override
  String get mediaLibraryPrefsVerifyArtists =>
      'Use an online service to improve guest artist detection';

  @override
  String get mediaLibraryPrefsVerifyArtistsHint =>
      'Sends artist names to MusicBrainz, to keep names such as \"Above & Beyond\" whole.';

  @override
  String mediaLibraryPrefsVerifyArtistsProgress(int checked, int total) {
    return 'Checked $checked of $total';
  }

  @override
  String get mediaLibraryPrefsHideGuestArtists => 'Hide guest-only artists';

  @override
  String get mediaLibraryPrefsHideGuestArtistsHint =>
      'Leaves out artists who only appear as a guest on someone else\'s track.';

  @override
  String get mediaLibraryPrefsParseCollaboratorsHint =>
      'Lists \"Artist feat. Guest\" under both artists, not as an artist of its own.';

  @override
  String get mediaLibraryPrefsSplitAmpersandsHint =>
      'Also treats \"Artist & Artist\" as two artists. Leave off for names that contain an &.';

  @override
  String get mediaLibraryPrefsSortPodcasts => 'Sort podcasts by';

  @override
  String get mediaLibraryPrefsSortAudiobooks => 'Sort audiobooks by';

  @override
  String get mediaLibraryPrefsSortBy => 'Sort by';

  @override
  String get mediaLibraryPrefsShow => 'Show';

  @override
  String get mediaLibraryPrefsAscending => 'Ascending';

  @override
  String get mediaLibraryPrefsDescending => 'Descending';

  @override
  String get mediaLibraryPrefsAsLibrary =>
      'Use the Media Library\'s sort order';

  @override
  String get mediaLibraryPrefsBookDefault => 'By book, then part';

  @override
  String get mlLayoutParts => 'Parts only';

  @override
  String mlMenuDownloadSized(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Download $count items ($size)',
      one: 'Download ($size)',
    );
    return '$_temp0';
  }

  @override
  String get downloadsRetry => 'Retry';

  @override
  String get downloadsFailed => 'Failed';

  @override
  String get downloadsPause => 'Pause download';

  @override
  String get downloadsResume => 'Resume download';

  @override
  String get downloadsRemove => 'Remove';

  @override
  String get downloadsFailedTitle => 'Download failed';

  @override
  String downloadsFailedBody(String title, String error) {
    return '$title could not be downloaded.\n\n$error\n\nTry again?';
  }

  @override
  String get downloadedBadge => 'Available offline';

  @override
  String get mediaLibraryPreferences => 'Media Library';

  @override
  String get mlAllArtists => 'All Artists';

  @override
  String get mlAllAudiobooks => 'All Audiobooks';

  @override
  String get mlColumnAlbum => 'Album';

  @override
  String get mlColumnAlbums => 'Albums';

  @override
  String get mlColumnArtist => 'Artist';

  @override
  String get mlColumnAuthor => 'Author';

  @override
  String get mlColumnBook => 'Book';

  @override
  String get mlColumnGenre => 'Genre';

  @override
  String get mlColumnNumber => '#';

  @override
  String get mlColumnProgress => 'Played';

  @override
  String get mlColumnPublished => 'Published';

  @override
  String get mlColumnRating => 'Rating';

  @override
  String get mlColumnSeries => 'Series';

  @override
  String get mlColumnTitle => 'Title';

  @override
  String get mlColumnTracks => 'Tracks';

  @override
  String get mlColumnYear => 'Year';

  @override
  String get mlDetails => 'Details';

  @override
  String get mlEmpty =>
      'The library is empty. Click Add media... to add folders.';

  @override
  String get mlEmptyNoCommandBar =>
      'The library is empty. Choose File → Add media to Library... to add folders.';

  @override
  String get mlLayoutBrowser => 'Artists and albums beside the tracks';

  @override
  String get mlLayoutSplit => 'Artist and album panels above the tracks';

  @override
  String get mlLayoutTracks => 'Tracks only';

  @override
  String get mlNewPlaylistRow => 'New playlist...';

  @override
  String get mlSectionPlaylists => 'Playlists';

  @override
  String get mlMenuHideArtwork => 'Hide artwork';

  @override
  String get mlMenuRefresh => 'Refresh';

  @override
  String get mlMenuShowArtwork => 'Show artwork';

  @override
  String get mlSourceEmpty => 'There\'s nothing in this source yet.';

  @override
  String get mlStatsMostPlayed => 'Most played';

  @override
  String get mlTouchAll => 'All';

  @override
  String get mlTouchDone => 'Done';

  @override
  String get mlTouchNone => 'None';

  @override
  String get mlTouchSelect => 'Select';

  @override
  String mlTouchSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get mlTouchViewLayout => 'Layout';

  @override
  String get mlTouchViewSort => 'Sort by';

  @override
  String get mlTouchViewSortVideos => 'Sort videos by';

  @override
  String get noRating => 'No rating';

  @override
  String get mlAddPodcast => 'Add a podcast';

  @override
  String get mlPodcastSearchHeading =>
      'Nothing in your library matches. Podcasts that do:';

  @override
  String get mlPodcastSearching => 'Searching for podcasts…';

  @override
  String get mlPodcastSearchNone =>
      'Nothing in your library matches, and no podcast does either.';

  @override
  String get mlPodcastSearchFailed =>
      'Nothing in your library matches. The podcasts could not be searched.';

  @override
  String mlPodcastEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get mlPodcastAbout => 'About this show';

  @override
  String mlPodcastLatest(String date) {
    return 'latest $date';
  }

  @override
  String get mlPodcastRecentEpisodes => 'Recent episodes';

  @override
  String get mlPodcastDetailsLoading => 'Reading the show\'s feed…';

  @override
  String get mlPodcastDetailsFailed => 'Couldn\'t read this show\'s feed.';

  @override
  String get mlPodcastBackToResults => 'Back to results';

  @override
  String get mlLayoutStations => 'Station list';

  @override
  String get mlLayoutStationCovers => 'Station logos';

  @override
  String get mlStation => 'Station';

  @override
  String get mlStationGenre => 'Genre';

  @override
  String get mlStationQuality => 'Quality';

  @override
  String get mlStationFavorite => 'Favorite';

  @override
  String get mlStationsLoading => 'Loading stations…';

  @override
  String get mlPodcastSubscribe => 'Subscribe';

  @override
  String get mlRowMore => 'More actions';

  @override
  String get mlSourceSignInLapsed => 'Your sign-in expired or was refused.';

  @override
  String get mlPickSource => 'Choose a source';
}
