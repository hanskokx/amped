import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'library_browser_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of LibraryBrowserLocalizations
/// returned by `LibraryBrowserLocalizations.of(context)`.
///
/// Applications need to include `LibraryBrowserLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/library_browser_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: LibraryBrowserLocalizations.localizationsDelegates,
///   supportedLocales: LibraryBrowserLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the LibraryBrowserLocalizations.supportedLocales
/// property.
abstract class LibraryBrowserLocalizations {
  LibraryBrowserLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static LibraryBrowserLocalizations of(BuildContext context) {
    return Localizations.of<LibraryBrowserLocalizations>(
      context,
      LibraryBrowserLocalizations,
    )!;
  }

  static const LocalizationsDelegate<LibraryBrowserLocalizations> delegate =
      _LibraryBrowserLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Button that retries loading the online skin library after a failure.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get skinBrowserRetry;

  /// Media Library menu entry that creates an empty playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get mlNewPlaylist;

  /// Media Library menu entry that imports a playlist file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Import playlist from file...'**
  String get mlImportPlaylist;

  /// Media Library menu entry that exports a playlist to a file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Export playlist...'**
  String get mlExportPlaylist;

  /// Media Library menu entry that adds folders to the library. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Add media to Library...'**
  String get mlAddMedia;

  /// Media Library menu entry that adds the tracks of the current playlist to the library.
  ///
  /// In en, this message translates to:
  /// **'Add current playlist to Library'**
  String get mlAddPlaylist;

  /// Label of the Media Library search field.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get mlSearch;

  /// Media Library button that appends the selected tracks to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Enqueue'**
  String get mlEnqueue;

  /// Media Library button that appends every track shown to the playlist, when none is selected.
  ///
  /// In en, this message translates to:
  /// **'Enqueue All'**
  String get mlEnqueueAll;

  /// Media Library button that appends the selected tracks to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Enqueue Selected'**
  String get mlEnqueueSelected;

  /// Media Library button that plays every track shown, when none is selected.
  ///
  /// In en, this message translates to:
  /// **'Play All'**
  String get mlPlayAll;

  /// Media Library button that plays the selected tracks.
  ///
  /// In en, this message translates to:
  /// **'Play Selected'**
  String get mlPlaySelected;

  /// Hint shown on the Add media button while a scan runs: pressing it again cancels the scan.
  ///
  /// In en, this message translates to:
  /// **'Press again to cancel'**
  String get mlCancelPrompt;

  /// Label of the Media Library button that adds folders. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Add media...'**
  String get mlAddMediaButton;

  /// First entry of the album list in the Media Library; selecting it shows every album.
  ///
  /// In en, this message translates to:
  /// **'All Albums'**
  String get mlAllAlbums;

  /// First entry of the podcast list in the Media Library's podcast view; selecting it shows the episodes of every podcast.
  ///
  /// In en, this message translates to:
  /// **'All Podcasts'**
  String get mlAllPodcasts;

  /// Heading of the Media Library's source tree section with the audiobooks of servers.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get mlSectionAudiobooks;

  /// First row of a split panel, standing for everything in it; the count is such as '3 artists'.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String mlAllWithCount(String count);

  /// Toggle in the Media Library that leaves out the movies, episodes, seasons and shows that were watched.
  ///
  /// In en, this message translates to:
  /// **'Hide watched'**
  String get mlHideWatched;

  /// Tooltip of the toggle that hides what was watched.
  ///
  /// In en, this message translates to:
  /// **'Leave out movies and episodes that were watched, and the seasons and shows made of them'**
  String get mlHideWatchedTip;

  /// Toggle in the Media Library's View sheet that shows a frame of the video itself for videos without a poster.
  ///
  /// In en, this message translates to:
  /// **'Video thumbnails'**
  String get mlVideoThumbnails;

  /// Toggle in the Media Library that leaves out the podcast episodes and audiobook parts that were listened to.
  ///
  /// In en, this message translates to:
  /// **'Hide listened to'**
  String get mlHideListened;

  /// Tooltip of the toggle that hides what was listened to.
  ///
  /// In en, this message translates to:
  /// **'Leave out episodes and parts that were listened to, and the podcasts and books made of them'**
  String get mlHideListenedTip;

  /// Tooltip of the arrow beside the covers button of the Media Library, which opens a slider for how big the covers are.
  ///
  /// In en, this message translates to:
  /// **'Cover size'**
  String get mlCoverSize;

  /// Tooltip of the button that shows the Media Library as a grid of covers above the tracks.
  ///
  /// In en, this message translates to:
  /// **'Artist and album covers beside the tracks'**
  String get mlLayoutCovers;

  /// Tooltip of the Media Library button that lists the audiobooks beside their parts.
  ///
  /// In en, this message translates to:
  /// **'Books beside the parts'**
  String get mlLayoutBooksList;

  /// Tooltip of the Media Library button that shows panels of authors, series and books above the parts.
  ///
  /// In en, this message translates to:
  /// **'Author, series and book panels above the parts'**
  String get mlLayoutBooksSplit;

  /// Tooltip of the Media Library button that lists the podcasts beside their episodes.
  ///
  /// In en, this message translates to:
  /// **'Podcasts beside the episodes'**
  String get mlLayoutPodcastsList;

  /// Tooltip of the Media Library button that lists TV shows and seasons beside the episodes.
  ///
  /// In en, this message translates to:
  /// **'Shows and seasons beside the episodes'**
  String get mlLayoutShowsList;

  /// Tooltip of the Media Library button that shows panels of TV shows and seasons above the episodes.
  ///
  /// In en, this message translates to:
  /// **'Show and season panels above the episodes'**
  String get mlLayoutShowsSplit;

  /// Tooltip of the Media Library button that lists only the movies.
  ///
  /// In en, this message translates to:
  /// **'Movies only'**
  String get mlLayoutMovies;

  /// Tooltip of the Media Library button that shows a server's categories and playlists beside its movies.
  ///
  /// In en, this message translates to:
  /// **'Category and playlist panels above the movies'**
  String get mlLayoutMovieCategories;

  /// Heading of the column with when a movie or episode came out, in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Aired'**
  String get mlColumnAired;

  /// Heading of the column with when an item was added to its server, in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get mlColumnAdded;

  /// Heading of the column with when a movie or episode was last watched, in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Last watched'**
  String get mlColumnLastWatched;

  /// Choice of how movies and shows are ordered: by name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mlVideoSortName;

  /// Choice of how movies and shows are ordered: the last watched first.
  ///
  /// In en, this message translates to:
  /// **'Recently watched'**
  String get mlVideoSortWatched;

  /// Choice of how movies and shows are ordered: the newest first.
  ///
  /// In en, this message translates to:
  /// **'Recently aired'**
  String get mlVideoSortAired;

  /// Choice of how movies and shows are ordered: the last added to the server first.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get mlVideoSortAdded;

  /// Tooltip of the button that changes how movies and shows are ordered.
  ///
  /// In en, this message translates to:
  /// **'Order by (click for the next)'**
  String get mlVideoSortTip;

  /// Choice of which movies and shows are listed: all of them.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mlVideoFilterAll;

  /// Choice of which shows are listed: those with episodes watched and others still to watch.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get mlVideoFilterWatching;

  /// Choice of which movies are listed: those started and not finished.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get mlVideoFilterInProgress;

  /// Choice of which movies and shows are listed: those with something not watched yet.
  ///
  /// In en, this message translates to:
  /// **'Unwatched'**
  String get mlVideoFilterUnwatched;

  /// Tooltip of the button that changes which movies and shows are listed.
  ///
  /// In en, this message translates to:
  /// **'Show (click for the next)'**
  String get mlVideoFilterTip;

  /// Heading of the panel of categories (genres) of movies in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get mlColumnCategory;

  /// Heading of the panel of a server's playlists in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get mlColumnPlaylist;

  /// Heading of the count of movies in a panel of the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get mlColumnMovies;

  /// How many categories.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}}'**
  String mlCategoryCount(int count);

  /// How many playlists.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 playlist} other{{count} playlists}}'**
  String mlPlaylistCount(int count);

  /// Tooltip of the Media Library button that shows the audiobooks as a grid of covers above their parts.
  ///
  /// In en, this message translates to:
  /// **'Book covers above the parts'**
  String get mlLayoutBookCovers;

  /// Tooltip of the Media Library button that shows the podcasts as a grid of covers above their episodes.
  ///
  /// In en, this message translates to:
  /// **'Podcast covers above the episodes'**
  String get mlLayoutPodcastCovers;

  /// Tooltip of the Media Library button that shows movies as a grid of covers under the category and playlist panels.
  ///
  /// In en, this message translates to:
  /// **'Category and playlist panels above the movie covers'**
  String get mlLayoutMovieCovers;

  /// Tooltip of the Media Library button that shows movies as only a grid of covers, with no category or playlist panels.
  ///
  /// In en, this message translates to:
  /// **'Movie covers only'**
  String get mlLayoutMovieCoversOnly;

  /// Tooltip of the Media Library button that shows TV shows, their seasons and their episodes as grids of covers.
  ///
  /// In en, this message translates to:
  /// **'Covers of the shows, seasons and episodes'**
  String get mlLayoutShowCovers;

  /// Tooltip of the Media Library button that lists only the episodes of TV shows.
  ///
  /// In en, this message translates to:
  /// **'Episodes only'**
  String get mlLayoutEpisodes;

  /// Tooltip of the Media Library button that lists the artists, then the albums of the artist picked, then the tracks of the album picked.
  ///
  /// In en, this message translates to:
  /// **'Artists, then albums, then tracks'**
  String get mlLayoutDrill;

  /// Heading of the column with how many books an author or series has.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get mlColumnBooks;

  /// Heading of the column with how many parts (audio files) an author or book has.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get mlColumnParts;

  /// How many authors, in the first row of the authors panel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 author} other{{count} authors}}'**
  String mlAuthorCount(int count);

  /// How many series, in the first row of the series panel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 series} other{{count} series}}'**
  String mlSeriesCount(int count);

  /// How many books, in the first row of the books panel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String mlBookCount(int count);

  /// Heading of the column with the podcast an episode belongs to, in the Media Library's podcast view when episodes of several podcasts are listed.
  ///
  /// In en, this message translates to:
  /// **'Podcast'**
  String get mlColumnPodcast;

  /// Heading of the episode title column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get mlColumnEpisode;

  /// Heading of the group of resume settings on the Audio preferences page, and of the Media Library's section for podcasts and audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks and Podcasts'**
  String get audiobooksAndPodcasts;

  /// Heading of the Media Library's source tree section with the play statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get mlSectionStatistics;

  /// Heading of the Media Library's source tree section with the discs in the drives.
  ///
  /// In en, this message translates to:
  /// **'Discs'**
  String get mlSectionDiscs;

  /// Heading of the Media Library's source tree section with the internet radio stations.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get mlSectionRadio;

  /// Media Library source that lists the videos played most often.
  ///
  /// In en, this message translates to:
  /// **'Most played videos'**
  String get mlStatsMostPlayedVideos;

  /// Media Library source that lists the podcasts played most often (episodes counted per podcast).
  ///
  /// In en, this message translates to:
  /// **'Most played podcasts'**
  String get mlStatsMostPlayedPodcasts;

  /// Media Library source that lists the songs played last.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get mlStatsRecentlyPlayed;

  /// Heading of the column with where in the item a bookmark starts, in the Media Library's list of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get mlColumnPosition;

  /// Heading of the column with the user's own note on a bookmark, in the Media Library's list of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get mlColumnNote;

  /// Status line under the Media Library's list of bookmarks: how many are listed, or selected. {count} is the number of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bookmark} other{{count} bookmarks}}'**
  String mlBookmarkCount(int count);

  /// Shown in a play statistics list when nothing was played yet.
  ///
  /// In en, this message translates to:
  /// **'Nothing played yet.'**
  String get mlStatsNothingPlayed;

  /// How often an item was played, in a play statistics list. {count} is the number of plays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 play} other{{count} plays}}'**
  String mlStatsPlays(int count);

  /// Row under the saved playlists in the Media Library's source tree; saves the player's playlist as a new saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save current playlist...'**
  String get mlSavePlaylistRow;

  /// Button under a server's playlist that keeps its tracks as a saved playlist of the app.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get mlSaveCopy;

  /// Short label of the button under the saved playlists on a phone or tablet that creates an empty playlist.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get mlNewPlaylistShort;

  /// Short label of the button under the saved playlists on a phone or tablet that saves the player's playlist as a new saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save queue'**
  String get mlSavePlaylistShort;

  /// Short label of the button under the saved playlists on a phone or tablet that reads playlist files into new saved playlists.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get mlImportPlaylistShort;

  /// Row under the saved playlists in the Media Library's source tree; reads playlist files into new saved playlists.
  ///
  /// In en, this message translates to:
  /// **'Import playlist...'**
  String get mlImportPlaylistRow;

  /// Context menu item of a saved playlist in the Media Library that writes it to a file.
  ///
  /// In en, this message translates to:
  /// **'Export...'**
  String get mlMenuExportPlaylist;

  /// Button in the Media Library that saves the player's playlist as a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save current playlist'**
  String get mlSavePlaylistButton;

  /// Heading of the Media Library's source tree section with the local source.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get mlSectionLocal;

  /// Heading of the Media Library's source tree section with the videos of each source.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get mlSectionVideos;

  /// Heading of the panel of TV shows in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get mlColumnShow;

  /// Heading of the panel of seasons in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get mlColumnSeason;

  /// Heading of the count of a show's seasons.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get mlColumnSeasons;

  /// Heading of the count of a season's episodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get mlColumnEpisodes;

  /// How many TV shows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 show} other{{count} shows}}'**
  String mlShowCount(int count);

  /// How many seasons.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 season} other{{count} seasons}}'**
  String mlSeasonCount(int count);

  /// Heading of the Media Library's source tree section with the remote sources that were added.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get mlSectionRemote;

  /// Heading of the Media Library's source tree section with the podcasts that were added.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get mlSectionPodcasts;

  /// Shown under a Media Library source tree section that has no sources yet.
  ///
  /// In en, this message translates to:
  /// **'None added'**
  String get mlSectionNoSources;

  /// Button under a remote source's error in the Media Library when its login was lost or refused; it signs the source in again.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get mlSourceSignInAgain;

  /// Button under a remote source's error in the Media Library; it opens the source's settings, where the address or login can be corrected.
  ///
  /// In en, this message translates to:
  /// **'Fix...'**
  String get mlSourceFix;

  /// Heading in the Media Library's pane, under a rainy cloud, when a remote source could not be reached; the reason follows.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {name}'**
  String mlSourceOffline(String name);

  /// Message in the Media Library's track pane while a remote source is being contacted and has no tracks to list yet.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get mlSourceConnecting;

  /// Message in the Media Library's track pane when the selected source has no tracks to list.
  ///
  /// In en, this message translates to:
  /// **'This source can\'t be browsed yet.'**
  String get mlSourceUnavailable;

  /// Status shown while the library scans folders. {dots} is an animated trailing dot string, {count} the files found so far.
  ///
  /// In en, this message translates to:
  /// **'Scanning{dots} {count} files'**
  String mlScanning(int count, String dots);

  /// Media Library context menu entry that removes the selected tracks from the library without deleting files. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Remove item from Library} other{Remove items from Library}}'**
  String mlMenuRemove(int count);

  /// Bookmark context menu entry that renames the bookmark.
  ///
  /// In en, this message translates to:
  /// **'Rename...'**
  String get mlMenuRenameBookmark;

  /// Bookmark context menu entry that edits the note on the bookmark.
  ///
  /// In en, this message translates to:
  /// **'Edit note...'**
  String get mlMenuEditNote;

  /// Bookmark context submenu that moves the selected bookmarks into a folder.
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get mlMenuMoveToFolder;

  /// Menu entry that creates a folder of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'New folder...'**
  String get mlMenuNewFolder;

  /// Entry of the Move to folder submenu that takes bookmarks out of their folder.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get mlMenuNoFolder;

  /// Bookmark context menu entry that removes the selected bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get mlMenuRemoveBookmark;

  /// Bookmark folder context menu entry that renames the folder.
  ///
  /// In en, this message translates to:
  /// **'Rename...'**
  String get mlMenuRenameFolder;

  /// Bookmark folder context menu entry that deletes the folder, keeping its bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get mlMenuDeleteFolder;

  /// Media Library context menu entry that bookmarks the selected tracks. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Bookmark item} other{Bookmark items}}'**
  String mlMenuBookmark(int count);

  /// Media Library context menu entry that shows the selected tracks in the system file manager. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Explore item folder} other{Explore items folders}}'**
  String mlMenuExplore(int count);

  /// Media Library context menu entry that opens the metadata editor for the selected tracks. The trailing ellipsis marks that a dialog opens. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Edit metadata for item...} other{Edit metadata for items...}}'**
  String mlMenuEditMetadata(int count);

  /// Media Library context menu entry that opens the file info dialog for each selected track in turn. The trailing ellipsis marks that a dialog opens. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View file info...} other{View file info for items...}}'**
  String mlMenuFileInfo(int count);

  /// Part of the Media Library status line: how many artists are selected, shown before the album and track counts, e.g. "1 artist, 3 albums, 16 tracks". {count} is the number of selected artists.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 artist} other{{count} artists}}'**
  String mlArtistCount(int count);

  /// Part of the Media Library status line: how many albums are selected, e.g. "1 artist, 3 albums, 16 tracks". {count} is the number of selected albums.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 album} other{{count} albums}}'**
  String mlAlbumCount(int count);

  /// Menu entry that opens the Media Library window.
  ///
  /// In en, this message translates to:
  /// **'Open Media Library'**
  String get mlOpenLibrary;

  /// Menu entry that closes the Media Library window.
  ///
  /// In en, this message translates to:
  /// **'Close Media Library'**
  String get mlCloseLibrary;

  /// Phone and tablet app: Media Library button that empties the search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get mlTouchClearSearch;

  /// Phone app: Media Library button, beside the search field, that opens the sheet with the layout, sort and filters.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get mlTouchView;

  /// Phone app: heading in the Media Library's View sheet above the filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get mlTouchViewFilters;

  /// Phone app: Media Library Details sheet with several tracks selected: which of them is shown, as in 2 of 3.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String mlDetailsPage(int index, int count);

  /// Phone and tablet app: button under the tracks of a saved playlist that adds the tracks in the player's playlist to it.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get mlPlaylistAddShort;

  /// Phone and tablet app: button under the tracks of a saved playlist that removes the selected tracks from it.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get mlPlaylistRemoveShort;

  /// Phone and tablet app: heading of the sheet that picks tracks to add to a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Add to {name}'**
  String mlPlaylistPickTitle(String name);

  /// Phone and tablet app: button of the track picker that adds the tracks picked; with none picked it only says Add and does nothing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Add} =1{Add 1 track} other{Add {count} tracks}}'**
  String mlPlaylistPickAdd(int count);

  /// Phone and tablet app: button of the track picker that adds the player's playlist to the saved playlist.
  ///
  /// In en, this message translates to:
  /// **'From the player\'s queue'**
  String get mlPlaylistPickQueue;

  /// Phone and tablet app: marks a track in the picker that the saved playlist has already.
  ///
  /// In en, this message translates to:
  /// **'In playlist'**
  String get mlPlaylistPickInPlaylist;

  /// Phone and tablet app: button of the track picker that picks every track the search shows.
  ///
  /// In en, this message translates to:
  /// **'Pick shown'**
  String get mlPlaylistPickShown;

  /// Phone and tablet app: what the track picker says when the library has no track that matches.
  ///
  /// In en, this message translates to:
  /// **'No tracks to pick from.'**
  String get mlPlaylistPickNone;

  /// Heading of the video sorting and filtering preferences.
  ///
  /// In en, this message translates to:
  /// **'Movies and TV shows'**
  String get mediaLibraryPrefsVideos;

  /// Heading of the preferences group that sets, per panel of the Media Library, whether it shows covers.
  ///
  /// In en, this message translates to:
  /// **'Covers in panels'**
  String get mediaLibraryPrefsCovers;

  /// Hint under the heading of the per-panel covers preferences.
  ///
  /// In en, this message translates to:
  /// **'Choose for each panel whether it is a list, a list with a cover before each row, or a grid of covers.'**
  String get mediaLibraryPrefsCoversHint;

  /// Label of the choice of how the list of movies shows covers.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get mediaLibraryPrefsPanelMovies;

  /// Label of the choice of how the panel of TV shows shows covers.
  ///
  /// In en, this message translates to:
  /// **'TV shows'**
  String get mediaLibraryPrefsPanelShows;

  /// Label of the choice of how the panel of seasons shows covers.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get mediaLibraryPrefsPanelSeasons;

  /// Label of the choice of how the list of episodes shows covers.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get mediaLibraryPrefsPanelEpisodes;

  /// Label of the choice of how the panel of music artists shows covers.
  ///
  /// In en, this message translates to:
  /// **'Music artists'**
  String get mediaLibraryPrefsPanelArtists;

  /// Label of the choice of how the panel of music albums shows covers.
  ///
  /// In en, this message translates to:
  /// **'Music albums'**
  String get mediaLibraryPrefsPanelAlbums;

  /// Label of the choice of how the list of podcasts shows covers.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get mediaLibraryPrefsPanelPodcasts;

  /// Label of the choice of how the panel of audiobook authors shows covers.
  ///
  /// In en, this message translates to:
  /// **'Audiobook authors'**
  String get mediaLibraryPrefsPanelBookAuthors;

  /// Label of the choice of how the panel of audiobook series shows covers.
  ///
  /// In en, this message translates to:
  /// **'Audiobook series'**
  String get mediaLibraryPrefsPanelBookSeries;

  /// Label of the choice of how the panel of audiobooks shows covers.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get mediaLibraryPrefsPanelBooks;

  /// Choice: a panel is a plain list.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get mediaLibraryPrefsLookList;

  /// Choice: a panel is a list with a small cover before each row.
  ///
  /// In en, this message translates to:
  /// **'List with covers'**
  String get mediaLibraryPrefsLookListCovers;

  /// Choice: a panel is a grid of covers in place of a list.
  ///
  /// In en, this message translates to:
  /// **'Covers only'**
  String get mediaLibraryPrefsLookCovers;

  /// Heading of the music sorting preferences.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get mediaLibraryPrefsMusic;

  /// Switch: split artist tags such as 'Artist feat. Guest' into separate artist entries.
  ///
  /// In en, this message translates to:
  /// **'Parse collaborators'**
  String get mediaLibraryPrefsParseCollaborators;

  /// Switch: show each track's album artwork before its row in the music lists of the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Show music artwork in lists'**
  String get mediaLibraryPrefsAlbumArtwork;

  /// Subtitle of the switch that shows album artwork in the Media Library's music lists.
  ///
  /// In en, this message translates to:
  /// **'A small picture before each item'**
  String get mediaLibraryPrefsAlbumArtworkHint;

  /// Switch: show the podcast's artwork before each episode's row in the podcast lists of the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Show podcast artwork in lists'**
  String get mediaLibraryPrefsPodcastArtwork;

  /// Subtitle of the switch that shows podcast artwork in the Media Library's podcast lists.
  ///
  /// In en, this message translates to:
  /// **'A small picture before each item'**
  String get mediaLibraryPrefsPodcastArtworkHint;

  /// Switch: show the audiobook's artwork before each part's row in the audiobook lists of the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Show audiobook artwork in lists'**
  String get mediaLibraryPrefsBookArtwork;

  /// Subtitle of the switch that shows book artwork in the Media Library's audiobook lists.
  ///
  /// In en, this message translates to:
  /// **'A small picture before each item'**
  String get mediaLibraryPrefsBookArtworkHint;

  /// Heading of the Media Library preferences group that applies to every source: how artist, album and title names are sorted and listed.
  ///
  /// In en, this message translates to:
  /// **'Names'**
  String get mediaLibraryPrefsNames;

  /// Switch, for every media source: sort artist, album and title names without a leading article such as 'The', so 'The xx' sorts under X.
  ///
  /// In en, this message translates to:
  /// **'Ignore leading articles when sorting'**
  String get mediaLibraryPrefsIgnoreArticles;

  /// Hint under the ignore-articles switch. The quoted words are the articles from mediaLibrarySortArticles; translate them to match.
  ///
  /// In en, this message translates to:
  /// **'Names are shown unchanged; only the sort order skips \"The\", \"A\" and \"An\".'**
  String get mediaLibraryPrefsIgnoreArticlesHint;

  /// Switch under 'Ignore leading articles when sorting': list names with the leading article moved to the end, so 'The XX' appears as 'XX, The'.
  ///
  /// In en, this message translates to:
  /// **'Show articles at the end'**
  String get mediaLibraryPrefsArticlesAtEnd;

  /// Hint under the switch that moves leading articles to the end of names. The example name and article should read naturally in the language.
  ///
  /// In en, this message translates to:
  /// **'Lists \"The XX\" as \"XX, The\" wherever names are listed.'**
  String get mediaLibraryPrefsArticlesAtEndHint;

  /// Comma-separated leading articles that sorting skips when 'Ignore leading articles' is on. Lowercase; localize to the language's articles, e.g. 'der, die, das, ein, eine' in German.
  ///
  /// In en, this message translates to:
  /// **'the, a, an'**
  String get mediaLibrarySortArticles;

  /// Switch: split artist names at ampersands when parsing collaborators is enabled.
  ///
  /// In en, this message translates to:
  /// **'Split on &'**
  String get mediaLibraryPrefsSplitAmpersands;

  /// Switch: check with an online service which names are one artist, when parsing collaborators is enabled.
  ///
  /// In en, this message translates to:
  /// **'Use an online service to improve guest artist detection'**
  String get mediaLibraryPrefsVerifyArtists;

  /// Subtitle of the artist verification switch: what is sent, to whom, and why.
  ///
  /// In en, this message translates to:
  /// **'Sends artist names to MusicBrainz, to keep names such as \"Above & Beyond\" whole.'**
  String get mediaLibraryPrefsVerifyArtistsHint;

  /// Subtitle of the artist verification switch while names are being checked.
  ///
  /// In en, this message translates to:
  /// **'Checked {checked} of {total}'**
  String mediaLibraryPrefsVerifyArtistsProgress(int checked, int total);

  /// Switch: leave artists who only appear as guests out of the artist lists.
  ///
  /// In en, this message translates to:
  /// **'Hide guest-only artists'**
  String get mediaLibraryPrefsHideGuestArtists;

  /// Subtitle of the switch that hides guest-only artists: who is left out of the artist lists.
  ///
  /// In en, this message translates to:
  /// **'Leaves out artists who only appear as a guest on someone else\'s track.'**
  String get mediaLibraryPrefsHideGuestArtistsHint;

  /// Subtitle of the switch that splits artist tags into separate artists: what turning it on does.
  ///
  /// In en, this message translates to:
  /// **'Lists \"Artist feat. Guest\" under both artists, not as an artist of its own.'**
  String get mediaLibraryPrefsParseCollaboratorsHint;

  /// Subtitle of the switch that splits artist names at ampersands: what it does, and when to leave it off.
  ///
  /// In en, this message translates to:
  /// **'Also treats \"Artist & Artist\" as two artists. Leave off for names that contain an &.'**
  String get mediaLibraryPrefsSplitAmpersandsHint;

  /// Preferences label over the radios that pick how podcast episodes are sorted in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Sort podcasts by'**
  String get mediaLibraryPrefsSortPodcasts;

  /// Preferences label over the radios that pick how audiobooks are sorted in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Sort audiobooks by'**
  String get mediaLibraryPrefsSortAudiobooks;

  /// Label of a choice of how a list is sorted.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get mediaLibraryPrefsSortBy;

  /// Label of a choice of which movies and shows are listed.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get mediaLibraryPrefsShow;

  /// Segment of the sort order control: sorts a list from first to last.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get mediaLibraryPrefsAscending;

  /// Segment of the sort order control: sorts a list from last to first.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get mediaLibraryPrefsDescending;

  /// Choice of sorting music: in the order the library has it.
  ///
  /// In en, this message translates to:
  /// **'Use the Media Library\'s sort order'**
  String get mediaLibraryPrefsAsLibrary;

  /// Choice of sorting audiobooks: by book, then by part.
  ///
  /// In en, this message translates to:
  /// **'By book, then part'**
  String get mediaLibraryPrefsBookDefault;

  /// Media Library layout button for audiobooks: the parts of all the books in one list.
  ///
  /// In en, this message translates to:
  /// **'Parts only'**
  String get mlLayoutParts;

  /// Media Library context menu entry that saves the selected remote items for offline listening, with the space they will take. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Download ({size})} other{Download {count} items ({size})}}'**
  String mlMenuDownloadSized(int count, String size);

  /// Downloads screen: tooltip of the button that tries a failed download again.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get downloadsRetry;

  /// Downloads screen: status of a download that failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadsFailed;

  /// Tooltip of the button that pauses a download in progress.
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get downloadsPause;

  /// Tooltip of the button that continues a paused download.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get downloadsResume;

  /// Button that removes a failed download from the queue.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get downloadsRemove;

  /// Title of the dialog that tells a download failed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get downloadsFailedTitle;

  /// Body of the dialog that tells a download failed and asks to retry it.
  ///
  /// In en, this message translates to:
  /// **'{title} could not be downloaded.\n\n{error}\n\nTry again?'**
  String downloadsFailedBody(String title, String error);

  /// Tooltip of the badge on an item that has a copy on this device.
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get downloadedBadge;

  /// Preferences page for the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get mediaLibraryPreferences;

  /// First entry of the artist list in the Media Library; selecting it shows every artist.
  ///
  /// In en, this message translates to:
  /// **'All Artists'**
  String get mlAllArtists;

  /// First entry of the book list in the Media Library's audiobook view; selecting it shows the parts of every book.
  ///
  /// In en, this message translates to:
  /// **'All Audiobooks'**
  String get mlAllAudiobooks;

  /// Heading of the album column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get mlColumnAlbum;

  /// Heading of the column with how many albums an artist has, in the Media Library's split panels.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get mlColumnAlbums;

  /// Heading of the artist column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get mlColumnArtist;

  /// Heading of the authors panel of the Media Library's audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get mlColumnAuthor;

  /// Heading of the column with the audiobook a part belongs to.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get mlColumnBook;

  /// Heading of the genre column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get mlColumnGenre;

  /// Heading of the episode number column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'#'**
  String get mlColumnNumber;

  /// Heading of the column with how much of an episode was played, in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Played'**
  String get mlColumnProgress;

  /// Heading of the release date column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get mlColumnPublished;

  /// Heading of the column with the stars the user gave a song, video or episode, in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get mlColumnRating;

  /// Heading of the series panel of the Media Library's audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get mlColumnSeries;

  /// Heading of the title column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get mlColumnTitle;

  /// Heading of the column with how many tracks an artist or album has, in the Media Library's split panels.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get mlColumnTracks;

  /// Heading of the column with the year an album or book came out, in the Media Library's panels.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get mlColumnYear;

  /// Heading of the panel with the picture and description of a podcast or episode in the Media Library's podcast view; clicking it folds the panel away or shows it again.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get mlDetails;

  /// Message shown on desktop when the local library has no tracks yet and the command bar shows its Add media... button.
  ///
  /// In en, this message translates to:
  /// **'The library is empty. Click Add media... to add folders.'**
  String get mlEmpty;

  /// Message shown on desktop when the local library has no tracks yet and the skin hides the command bar, so there is no Add media... button to name.
  ///
  /// In en, this message translates to:
  /// **'The library is empty. Choose File → Add media to Library... to add folders.'**
  String get mlEmptyNoCommandBar;

  /// Tooltip of the Media Library button that lists the artists and their albums beside the tracks.
  ///
  /// In en, this message translates to:
  /// **'Artists and albums beside the tracks'**
  String get mlLayoutBrowser;

  /// Tooltip of the Media Library button that shows the artists and the albums in two panels above the tracks.
  ///
  /// In en, this message translates to:
  /// **'Artist and album panels above the tracks'**
  String get mlLayoutSplit;

  /// Tooltip of the Media Library button that shows the tracks with no artists or albums beside them.
  ///
  /// In en, this message translates to:
  /// **'Tracks only'**
  String get mlLayoutTracks;

  /// Media Library source tree entry that creates an empty playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist...'**
  String get mlNewPlaylistRow;

  /// Heading of the Media Library's source tree section with the saved playlists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get mlSectionPlaylists;

  /// Item of a Media Library menu (right-click on tracks, or on the empty space of a view): hides the artwork of the kind of content the view shows, such as the album covers of music rows.
  ///
  /// In en, this message translates to:
  /// **'Hide artwork'**
  String get mlMenuHideArtwork;

  /// Item of the menu of the empty space of a Media Library view (right-click, or long press by touch): reads what the view lists anew from its server, such as fetching the new episodes of the podcasts shown.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get mlMenuRefresh;

  /// Item of a Media Library menu (right-click on tracks, or on the empty space of a view): shows the artwork of the kind of content the view shows, such as the album covers of music rows.
  ///
  /// In en, this message translates to:
  /// **'Show artwork'**
  String get mlMenuShowArtwork;

  /// Message in the Media Library's track pane when a source other than the desktop's local library has no tracks.
  ///
  /// In en, this message translates to:
  /// **'There\'s nothing in this source yet.'**
  String get mlSourceEmpty;

  /// Media Library source that lists the songs played most often.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get mlStatsMostPlayed;

  /// Phone and tablet app: Media Library button that selects every track listed.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mlTouchAll;

  /// Phone app: Media Library button that ends selecting several rows.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get mlTouchDone;

  /// Phone and tablet app: Media Library button that clears the selection, shown in place of All once every track listed is selected.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get mlTouchNone;

  /// Phone and tablet app: Media Library switch that makes taps select several rows.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get mlTouchSelect;

  /// Phone app: Media Library bar that says how many rows are selected while selecting.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String mlTouchSelectedCount(int count);

  /// Phone app: heading in the Media Library's View sheet above the ways to lay the library out.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get mlTouchViewLayout;

  /// Phone app: heading in the Media Library's View sheet above the columns to sort by.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get mlTouchViewSort;

  /// Phone app: heading in the Media Library's View sheet above the way movies, shows and videos are ordered, as Name, Recently watched, Recently aired and Recently added.
  ///
  /// In en, this message translates to:
  /// **'Sort videos by'**
  String get mlTouchViewSortVideos;

  /// Entry in the rating menu that clears an item's rating.
  ///
  /// In en, this message translates to:
  /// **'No rating'**
  String get noRating;

  /// Media Library: tooltip of the button beside the search field that opens the dialog for finding and subscribing to podcasts.
  ///
  /// In en, this message translates to:
  /// **'Add a podcast'**
  String get mlAddPodcast;

  /// Media Library: heading of the podcasts found below the search field when the library itself has no match.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your library matches. Podcasts that do:'**
  String get mlPodcastSearchHeading;

  /// Media Library: shown below the search field while the podcast directory is searched.
  ///
  /// In en, this message translates to:
  /// **'Searching for podcasts…'**
  String get mlPodcastSearching;

  /// Media Library: shown below the search field when neither the library nor the podcast directory has a match.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your library matches, and no podcast does either.'**
  String get mlPodcastSearchNone;

  /// Media Library: shown below the search field when the podcast directory could not be searched.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your library matches. The podcasts could not be searched.'**
  String get mlPodcastSearchFailed;

  /// How many episodes a podcast found by the search has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String mlPodcastEpisodeCount(int count);

  /// Button on a podcast search result that shows what is known of the show.
  ///
  /// In en, this message translates to:
  /// **'About this show'**
  String get mlPodcastAbout;

  /// When a podcast's newest episode came out. {date} is a date.
  ///
  /// In en, this message translates to:
  /// **'latest {date}'**
  String mlPodcastLatest(String date);

  /// Heading over the newest episodes of a podcast found by the search.
  ///
  /// In en, this message translates to:
  /// **'Recent episodes'**
  String get mlPodcastRecentEpisodes;

  /// Shown while the description of a podcast found by the search is read.
  ///
  /// In en, this message translates to:
  /// **'Reading the show\'s feed…'**
  String get mlPodcastDetailsLoading;

  /// Shown when the description of a podcast found by the search can't be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read this show\'s feed.'**
  String get mlPodcastDetailsFailed;

  /// On a narrow screen, leaves a podcast's details for the list of search results.
  ///
  /// In en, this message translates to:
  /// **'Back to results'**
  String get mlPodcastBackToResults;

  /// Tooltip of the button that lists radio stations in a table.
  ///
  /// In en, this message translates to:
  /// **'Station list'**
  String get mlLayoutStations;

  /// Tooltip of the button that shows radio stations as a grid of logos.
  ///
  /// In en, this message translates to:
  /// **'Station logos'**
  String get mlLayoutStationCovers;

  /// Column heading: the name of a radio station.
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get mlStation;

  /// Column heading: what a radio station plays.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get mlStationGenre;

  /// Column heading: a radio station's format and bitrate.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get mlStationQuality;

  /// Column heading, and what a screen reader calls the column: whether a radio station is a favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get mlStationFavorite;

  /// Shown while the radio directory is asked for stations.
  ///
  /// In en, this message translates to:
  /// **'Loading stations…'**
  String get mlStationsLoading;

  /// Media Library: button of a podcast found below the search field that subscribes to it.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get mlPodcastSubscribe;

  /// The button on a Media Library row, by touch, that opens what can be done with it.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get mlRowMore;

  /// Under the heading asking to sign in to a source again.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in expired or was refused.'**
  String get mlSourceSignInLapsed;

  /// On the button of a phone's Media Library that lists the sources, when none of them is picked.
  ///
  /// In en, this message translates to:
  /// **'Choose a source'**
  String get mlPickSource;
}

class _LibraryBrowserLocalizationsDelegate
    extends LocalizationsDelegate<LibraryBrowserLocalizations> {
  const _LibraryBrowserLocalizationsDelegate();

  @override
  Future<LibraryBrowserLocalizations> load(Locale locale) {
    return SynchronousFuture<LibraryBrowserLocalizations>(
      lookupLibraryBrowserLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_LibraryBrowserLocalizationsDelegate old) => false;
}

LibraryBrowserLocalizations lookupLibraryBrowserLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LibraryBrowserLocalizationsEn();
  }

  throw FlutterError(
    'LibraryBrowserLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
