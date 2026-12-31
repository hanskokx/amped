// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Amped';

  @override
  String get playlistEditor => 'Playlist Editor';

  @override
  String get preferences => 'Preferences...';

  @override
  String get menuAmped => 'Amped...';

  @override
  String get play => 'Play';

  @override
  String get file => 'File...';

  @override
  String get url => 'URL...';

  @override
  String get folder => 'Folder...';

  @override
  String get skins => 'Skins';

  @override
  String get skinBundleTitle => 'Skin pack';

  @override
  String get options => 'Options';

  @override
  String get playback => 'Playback';

  @override
  String get previous => 'Previous';

  @override
  String get pause => 'Pause';

  @override
  String get stop => 'Stop';

  @override
  String get next => 'Next';

  @override
  String get random => 'Random';

  @override
  String get videoPlay => 'Play';

  @override
  String get videoBack10 => 'Back 10 seconds';

  @override
  String get videoForward10 => 'Forward 10 seconds';

  @override
  String get videoBack15 => 'Back 15 seconds';

  @override
  String get videoForward15 => 'Forward 15 seconds';

  @override
  String get visPreviousVisualization => 'Previous visualization';

  @override
  String get visNextVisualization => 'Next visualization';

  @override
  String get visRandomVisualization => 'Random visualizations';

  @override
  String get visStatusPlaying => 'Playing';

  @override
  String get visStatusPaused => 'Paused';

  @override
  String get visStatusStopped => 'Stopped';

  @override
  String get videoAudio => 'Audio track';

  @override
  String get videoTrackUnsupported => 'Unsupported';

  @override
  String get alwaysOnTopVideoOnly => 'Always on top (Video only)';

  @override
  String get videoSubtitles => 'Subtitles';

  @override
  String get videoSubtitlesOff => 'Off';

  @override
  String videoSubtitleTrack(int number) {
    return 'Track $number';
  }

  @override
  String get videoExitFullscreen => 'Exit fullscreen';

  @override
  String get videoVolume => 'Volume';

  @override
  String get videoPosition => 'Position';

  @override
  String get fullscreen => 'Fullscreen';

  @override
  String get visualizerTitle => 'Visualizer';

  @override
  String get repeat => 'Repeat';

  @override
  String get shuffle => 'Shuffle';

  @override
  String get exit => 'Exit';

  @override
  String get timeElapsed => 'Time elapsed';

  @override
  String get timeRemaining => 'Time remaining';

  @override
  String get alwaysOnTop => 'Always On Top';

  @override
  String get playbackNotifications => 'Playback Notifications';

  @override
  String get nativeNotifications => 'Use System Notifications';

  @override
  String get doubleSizeMode => 'Doublesize mode';

  @override
  String get mainWindowShade => 'Main Window Shade';

  @override
  String get studioMenu => 'Studio';

  @override
  String get skinStudioMenu => 'Skin Studio...';

  @override
  String get skinStudioImportTitle => 'Import pictures';

  @override
  String get skinStudioImages => 'PNG and GIF pictures';

  @override
  String get skinStudioImportCursorTitle => 'Import cursor';

  @override
  String get skinStudioCursorFiles => 'Cursor files';

  @override
  String get skinStudioImportFontTitle => 'Add font';

  @override
  String get skinStudioFontFiles => 'Font files';

  @override
  String get skinStudioOpenTitle => 'Open Skin';

  @override
  String get skinStudioNewTitle => 'New Skin Project';

  @override
  String get skinStudioSaveTitle => 'Save Skin';

  @override
  String get skinStudioExportTitle => 'Export Skin';

  @override
  String get skinStudioSkinFiles => 'Skin files';

  @override
  String get skinStudioPreviewSuffix => 'preview';

  @override
  String get skinStudioWindowTitle => 'Skin Studio';

  @override
  String get skinBrowser => 'Skin Browser...';

  @override
  String get colorThemes => 'Color Themes';

  @override
  String get shareColorThemes => 'Share Between Skins';

  @override
  String get skinMenu => 'Skin';

  @override
  String get onlineSkinBrowser => 'Online Skin Browser...';

  @override
  String skinBrowserApplied(String name) {
    return '$name is now your skin';
  }

  @override
  String get windows => 'Windows';

  @override
  String get skinLayouts => 'Layouts';

  @override
  String get equalizer => 'Equalizer';

  @override
  String get video => 'Video';

  @override
  String get library => 'Library';

  @override
  String get visualization => 'Visualization';

  @override
  String get settings => 'Settings';

  @override
  String get windowShade => 'Window Shade';

  @override
  String get quit => 'Quit';

  @override
  String get load => 'Load';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get preset => 'Preset...';

  @override
  String get autoLoadPreset => 'Auto-load preset...';

  @override
  String get fromEqf => 'From EQF...';

  @override
  String get toEqf => 'To EQF...';

  @override
  String get undo => 'Undo';

  @override
  String get reset => 'Reset';

  @override
  String get playItems => 'Play item(s)';

  @override
  String get removeItems => 'Remove item(s)';

  @override
  String get cropFiles => 'Crop files';

  @override
  String get editMetadata => 'Edit metadata for selection...';

  @override
  String get viewFileInfo => 'View file info...';

  @override
  String get playlistEntry => 'Playlist entry';

  @override
  String get bookmarkItems => 'Bookmark item(s)';

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get bookmarkAddCurrent => 'Add current as bookmark';

  @override
  String get bookmarkPosition => 'Bookmark this position';

  @override
  String get bookmarkRenameTitle => 'Rename bookmark';

  @override
  String get bookmarkRenamePrompt => 'Bookmark name:';

  @override
  String get bookmarkNoteTitle => 'Edit note';

  @override
  String get bookmarkNotePrompt => 'Note:';

  @override
  String get bookmarkNewFolderTitle => 'New folder';

  @override
  String get bookmarkRenameFolderTitle => 'Rename folder';

  @override
  String get bookmarkFolderPrompt => 'Folder name:';

  @override
  String get bookmarkEdit => 'Edit bookmarks';

  @override
  String get bookmarkImport => 'Import bookmarks...';

  @override
  String get bookmarkImportTitle => 'Import bookmarks';

  @override
  String get bookmarkExport => 'Export bookmarks...';

  @override
  String get bookmarkExportTitle => 'Export bookmarks';

  @override
  String get bookmarkFiles => 'Bookmark files';

  @override
  String bookmarksImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks added',
      one: '1 bookmark added',
      zero: 'No new bookmarks',
    );
    return '$_temp0';
  }

  @override
  String get bookmarkFileUnreadable =>
      'This is not a bookmark file that Amped can read.';

  @override
  String get bookmarkExportFailed => 'The bookmarks could not be exported.';

  @override
  String get rateItems => 'Rate items';

  @override
  String get exploreItemsFolder => 'Explore item(s) folder';

  @override
  String get addFiles => 'Add file(s)';

  @override
  String get addFolder => 'Add folder';

  @override
  String get addUrl => 'Add URL';

  @override
  String get removeSelected => 'Remove selected';

  @override
  String get clearPlaylist => 'Clear playlist';

  @override
  String get remove => 'Remove...';

  @override
  String get removeAction => 'Remove';

  @override
  String get cancel => 'Cancel';

  @override
  String get selectAll => 'Select all';

  @override
  String get selectNone => 'Select none';

  @override
  String get invertSelection => 'Invert selection';

  @override
  String get sort => 'Sort';

  @override
  String get misc => 'Misc';

  @override
  String get sortByTitle => 'Sort list by title';

  @override
  String get sortByFilename => 'Sort list by filename';

  @override
  String get sortByPath => 'Sort list by path and filename';

  @override
  String get sortByArtist => 'Sort list by artist';

  @override
  String get sortByAlbum => 'Sort list by album';

  @override
  String get sortByArtistAlbum => 'Sort list by artist and album';

  @override
  String get reverseList => 'Reverse list';

  @override
  String get randomizeList => 'Randomize list';

  @override
  String get sortingPlaylist => 'Sorting playlist...';

  @override
  String sortingReadingTags(int done, int total) {
    return 'Sorting playlist: reading tags $done/$total';
  }

  @override
  String get fileInfo => 'File info';

  @override
  String get fileInfoEllipsis => 'File info...';

  @override
  String get rebuildTitles => 'Rebuild titles on selection';

  @override
  String get openPlaylist => 'Open playlist...';

  @override
  String get savePlaylist => 'Save playlist...';

  @override
  String get newPlaylist => 'New playlist (clear)';

  @override
  String get mlAddMediaTitle => 'Add media to Library';

  @override
  String get watchFoldersAddTitle => 'Watch folder';

  @override
  String newEpisodeTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new episodes',
      one: 'New episode',
    );
    return '$_temp0';
  }

  @override
  String newEpisodeLine(String podcast, String episode) {
    return '$podcast: $episode';
  }

  @override
  String newEpisodeMore(int count) {
    return 'and $count more';
  }

  @override
  String get artworkTitle => 'Artwork';

  @override
  String get mlColumnLength => 'Length';

  @override
  String get autoResume => 'Resume podcasts and audiobooks automatically';

  @override
  String get trayShowAmped => 'Show Amped';

  @override
  String get trayHideAmped => 'Hide Amped';

  @override
  String get crossfade => 'Crossfade between tracks';

  @override
  String get keepPitch => 'Keep the pitch when changing speed';

  @override
  String get actualTime => 'Show real time instead of track time';

  @override
  String get resumeTitle => 'Resume playback';

  @override
  String resumePrompt(String title, String position) {
    return 'You stopped \"$title\" at $position. Resume from there?';
  }

  @override
  String get resumeContinue => 'Resume';

  @override
  String get resumeStartOver => 'Start over';

  @override
  String get mlNewPlaylistTitle => 'New playlist';

  @override
  String mlPlaylistCopyName(String name) {
    return '$name copy';
  }

  @override
  String get mlMenuDuplicatePlaylist => 'Duplicate';

  @override
  String get mlMenuRatePlaylist => 'Rate playlist';

  @override
  String get mlMenuAddToPlaylist => 'Add to playlist';

  @override
  String get mlMenuNewPlaylist => 'New playlist...';

  @override
  String get mlSavePlaylistTitle => 'Save playlist';

  @override
  String get mlPlaylistNamePrompt => 'Name of the playlist:';

  @override
  String get mlPlaylistDefaultName => 'New playlist';

  @override
  String get mlRenamePlaylistTitle => 'Rename playlist';

  @override
  String get mlMenuRenamePlaylist => 'Rename...';

  @override
  String get mlMenuDeletePlaylist => 'Delete playlist';

  @override
  String get mlExportPlaylistTitle => 'Export playlist';

  @override
  String get mlImportPlaylistTitle => 'Import playlists';

  @override
  String get mlSourceLocal => 'Local';

  @override
  String mlSourceMovies(String name) {
    return '$name - Movies';
  }

  @override
  String mlSourceShows(String name) {
    return '$name - TV shows';
  }

  @override
  String mlSeason(int number) {
    return 'Season $number';
  }

  @override
  String get mlSourceAll => 'All';

  @override
  String get sourceChoiceMessage =>
      'More than one source has this. Which copy do you want?';

  @override
  String get sourceChoiceBest => 'Best quality';

  @override
  String get sourceChoiceThisDevice => 'This device';

  @override
  String get sourceChoiceNoDetails => 'No quality details';

  @override
  String sourceChoiceKbps(int value) {
    return '$value kbps';
  }

  @override
  String sourceChoiceKhz(String value) {
    return '$value kHz';
  }

  @override
  String get sourceChoiceMono => 'Mono';

  @override
  String get sourceChoiceStereo => 'Stereo';

  @override
  String sourceChoiceChannels(int count) {
    return '$count channels';
  }

  @override
  String sourceChoiceRemember(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use this source for the $count remaining items',
      one: 'Use this source for the 1 remaining item',
    );
    return '$_temp0';
  }

  @override
  String get mlSourceAllMovies => 'All movies';

  @override
  String get mlSourceAllShows => 'All TV shows';

  @override
  String mlTrackCount(int count) {
    return '$count items';
  }

  @override
  String mlMenuPlay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Play items',
      one: 'Play item',
    );
    return '$_temp0';
  }

  @override
  String mlMenuEnqueue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enqueue items',
      one: 'Enqueue item',
    );
    return '$_temp0';
  }

  @override
  String mlMenuMarkPlayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark episodes as played',
      one: 'Mark episode as played',
    );
    return '$_temp0';
  }

  @override
  String mlMenuMarkUnplayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark episodes as unplayed',
      one: 'Mark episode as unplayed',
    );
    return '$_temp0';
  }

  @override
  String mlMenuMarkBookPlayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark books as finished',
      one: 'Mark book as finished',
    );
    return '$_temp0';
  }

  @override
  String mlMenuMarkBookUnplayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark books as not started',
      one: 'Mark book as not started',
    );
    return '$_temp0';
  }

  @override
  String get mlMenuRefreshBooks => 'Refresh audiobooks';

  @override
  String get podcastAddTitle => 'Add a podcast';

  @override
  String get mlMenuUnsubscribe => 'Unsubscribe';

  @override
  String get mlMenuRefreshSource => 'Refresh';

  @override
  String unsubscribeServerQuestion(String name, String server) {
    return 'Unsubscribe from $name? This removes it from $server for everyone who uses that server, along with their listening progress.';
  }

  @override
  String unsubscribeRemoveDownloads(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Also remove the $count downloaded episodes from this device ($size)',
      one: 'Also remove the downloaded episode from this device ($size)',
    );
    return '$_temp0';
  }

  @override
  String get unsubscribeDeleteFiles =>
      'Also delete its episode files on the server';

  @override
  String get unsubscribeKeptFilesNote =>
      'If you keep the files, the server may add the podcast back when it next scans.';

  @override
  String unsubscribeFailed(String reason) {
    return 'Couldn\'t unsubscribe. $reason';
  }

  @override
  String get mlMenuRefreshPodcast => 'Check for new episodes';

  @override
  String mlMenuRate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rate items',
      one: 'Rate item',
    );
    return '$_temp0';
  }

  @override
  String get mlMenuGenerate => 'Generate playlist';

  @override
  String get mlGenerateSameArtist => 'More by the same artists';

  @override
  String get mlGenerateSameAlbum => 'From the same albums';

  @override
  String get mlGenerateSameGenre => 'In the same genres';

  @override
  String get mlGenerateSimilar => 'Similar (artist, genre or album)';

  @override
  String mlSelectedTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String get mlClearLibrary => 'Clear Library';

  @override
  String get mlClearLibraryConfirmTitle => 'Clear Library?';

  @override
  String get mlClearLibraryConfirm =>
      'This removes every track from the library. The files stay on disk.';

  @override
  String get mlClearLibraryConfirmWatchFolders =>
      'Tracks in watched folders are added again when those folders are next scanned.';

  @override
  String get mlPreferences => 'Media Library Preferences...';

  @override
  String get mainWindow => 'Main Window';

  @override
  String get mediaLibrary => 'Media Library';

  @override
  String get skinWindow => 'Skin Window';

  @override
  String get thinger => 'Thinger';

  @override
  String get ampedEqualizerWindow => 'Amped Equalizer';

  @override
  String get ampedPlaylistWindow => 'Amped Playlist Editor';

  @override
  String get ampedVideoWindow => 'Amped Video';

  @override
  String get ampedLibraryWindow => 'Amped Library';

  @override
  String get ampedThingerWindow => 'Amped Thinger';

  @override
  String get ampedVisualizationWindow => 'Amped Visualization';

  @override
  String get ampedAlbumArtWindow => 'Amped Album Art';

  @override
  String get albumArt => 'Album Art';

  @override
  String get refreshAlbumArt => 'Refresh album art';

  @override
  String get getAlbumArt => 'Get album art';

  @override
  String get openAlbumArtFolder => 'Open folder';

  @override
  String get lockAspectRatio => 'Lock aspect ratio';

  @override
  String get ampedPresetsTitle => 'Amped EQ Presets';

  @override
  String get ampedAutoLoadPresetsTitle => 'Amped EQ Auto-load Presets';

  @override
  String get ampedPreferencesTitle => 'Amped Preferences';

  @override
  String get updateTitle => 'Update available';

  @override
  String get aboutAmpedTitle => 'About Amped';

  @override
  String get skinsInstalled => 'Installed';

  @override
  String get skinsOnline => 'Browser';

  @override
  String get visBuiltInHeading => 'Built-in';

  @override
  String get visCustomHeading => 'Custom';

  @override
  String get visResetSettings => 'Reset settings';

  @override
  String get visStudioTitle => 'Visualizer Studio';

  @override
  String get exportVisPreset => 'Export...';

  @override
  String get removeVisPreset => 'Remove...';

  @override
  String removeVisPresetQuestion(String name) {
    return 'Remove the preset \"$name\"? Its file will be deleted.';
  }

  @override
  String get importVisPresetTitle => 'Import visualizer presets';

  @override
  String get exportVisPresetTitle => 'Export visualizer preset';

  @override
  String get visPresetFiles => 'Visualizer presets (*.ampvis)';

  @override
  String get ampedTagline => 'Crank it up.';

  @override
  String aboutVersion(String version, String buildNumber) {
    return 'Version $version ($buildNumber)';
  }

  @override
  String get buyMeACoffee => 'Buy me a coffee';

  @override
  String get aboutLicenses => 'Licenses';

  @override
  String get aboutReportBug => 'Report a bug';

  @override
  String get aboutReportBugNote =>
      'The issue page is open, with the latest log lines filled in. The log is on your clipboard: paste it into the report if it was cut short. Nothing is sent until you submit it there.';

  @override
  String get aboutReportBugFailed =>
      'The issue page could not be opened. The log is on your clipboard.';

  @override
  String get macAboutMenu => 'About Amped';

  @override
  String get macHideMenu => 'Hide Amped';

  @override
  String get macQuitMenu => 'Quit Amped';

  @override
  String get openAction => 'Open';

  @override
  String get close => 'Close';

  @override
  String get noPresets => 'No presets';

  @override
  String get presetName => 'Preset name';

  @override
  String get defaultPreset => 'Default';

  @override
  String get enterPresetName => 'Enter a preset name.';

  @override
  String get ok => 'OK';

  @override
  String get defaults => 'Defaults';

  @override
  String get color => 'Color';

  @override
  String get red => 'Red';

  @override
  String get green => 'Green';

  @override
  String get blue => 'Blue';

  @override
  String get eqPresetClassical => 'Classical';

  @override
  String get eqPresetClub => 'Club';

  @override
  String get eqPresetDance => 'Dance';

  @override
  String get eqPresetFlat => 'Flat';

  @override
  String get eqPresetLaptop => 'Laptop speakers/headphones';

  @override
  String get eqPresetLargeHall => 'Large hall';

  @override
  String get eqPresetParty => 'Party';

  @override
  String get eqPresetPop => 'Pop';

  @override
  String get eqPresetReggae => 'Reggae';

  @override
  String get eqPresetRock => 'Rock';

  @override
  String get eqPresetSoft => 'Soft';

  @override
  String get eqPresetSka => 'Ska';

  @override
  String get eqPresetFullBass => 'Full Bass';

  @override
  String get eqPresetSoftRock => 'Soft Rock';

  @override
  String get eqPresetFullTreble => 'Full Treble';

  @override
  String get eqPresetFullBassTreble => 'Full Bass & Treble';

  @override
  String get eqPresetLive => 'Live';

  @override
  String get eqPresetTechno => 'Techno';

  @override
  String get eqPresetHall => 'Hall';

  @override
  String get eqPresetRoom => 'Room';

  @override
  String get eqPresetArena => 'Arena';

  @override
  String get eqPresetStudio => 'Studio';

  @override
  String get eqPresetStadium => 'Stadium';

  @override
  String get eqPresetSpace => 'Space';

  @override
  String get eqPresetSpokenWord => 'Spoken Word';

  @override
  String get addSkinsTitle => 'Add Skins';

  @override
  String get audioFiles => 'Audio files';

  @override
  String get videoFiles => 'Video files';

  @override
  String get videoAutoResume => 'Resume videos automatically';

  @override
  String get window => 'Window';

  @override
  String get playlistFiles => 'Playlist files';

  @override
  String get allFiles => 'All files (*.*)';

  @override
  String get allSupportedTypes => 'All supported types';

  @override
  String get skinFiles => 'skins (*.wsz;*.wal)';

  @override
  String get openFilesTitle => 'Open file(s)';

  @override
  String get openFolderTitle => 'Open folder';

  @override
  String get openUrlTitle => 'Open URL';

  @override
  String get addFilesToPlaylistTitle => 'Add file(s) to playlist';

  @override
  String get addFolderToPlaylistTitle => 'Add folder to playlist';

  @override
  String get addUrlToPlaylistTitle => 'Add URL to playlist';

  @override
  String get loadPlaylistTitle => 'Load playlist';

  @override
  String get m3uPlaylistType => 'M3U Playlist (*.m3u)';

  @override
  String get plsPlaylistType => 'PLS Playlist (*.pls)';

  @override
  String get m3u8PlaylistType => 'M3U8 Playlist (*.m3u8)';

  @override
  String get savePlaylistTitle => 'Save playlist';

  @override
  String get eqFiles => 'EQ files (*.eqf)';

  @override
  String get loadEqFileTitle => 'Load EQ file';

  @override
  String get saveEqFileTitle => 'Save EQ file';

  @override
  String get saveAsTypeLabel => 'Save as type:';

  @override
  String get enterUrlPrompt => 'Enter the URL of a file to play:';

  @override
  String get jumpToFileTitle => 'Jump to file';

  @override
  String get fileInfoTitle => 'File Info';

  @override
  String get tagTrack => 'Track #';

  @override
  String get tagDisc => 'Disc #';

  @override
  String get tagBpm => 'BPM';

  @override
  String get tagTitle => 'Title';

  @override
  String get tagArtist => 'Artist';

  @override
  String get tagAlbum => 'Album';

  @override
  String get tagAlbumArtist => 'Album Artist';

  @override
  String get tagYear => 'Year';

  @override
  String get tagGenre => 'Genre';

  @override
  String get tagComment => 'Comment';

  @override
  String get tagComposer => 'Composer';

  @override
  String get tagPublisher => 'Publisher';

  @override
  String get tagAcoustIdFingerprint => 'AcoustID Fingerprint';

  @override
  String get fileInfoAddress => 'Address';

  @override
  String get saveArtworkAs => 'Save As...';

  @override
  String get imageFiles => 'Image Files';

  @override
  String get loadArtworkTitle => 'Load Artwork';

  @override
  String get saveArtworkTitle => 'Save Artwork';

  @override
  String get jpegFiles => 'JPEG Files';

  @override
  String get pngFiles => 'PNG Files';

  @override
  String get gifFiles => 'GIF Files';

  @override
  String get bmpFiles => 'BMP Files';

  @override
  String get webpFiles => 'WebP Files';

  @override
  String get editMetadataTitle => 'Edit Item Metadata';

  @override
  String itemsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items selected',
      one: '1 item selected',
    );
    return '$_temp0';
  }

  @override
  String filesUnreadableSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files can\'t be read and will be left alone.',
      one: '1 file can\'t be read and will be left alone.',
    );
    return '$_temp0';
  }

  @override
  String updatingFiles(int done, int total) {
    return 'Updating $done of $total...';
  }

  @override
  String get updateAction => 'Update';

  @override
  String get fieldNotStorable => 'These files can\'t store this field';

  @override
  String fieldMultipleValues(int count) {
    return '$count different values, kept unless ticked';
  }

  @override
  String fieldSetInSome(int filled, int total) {
    return 'Set in $filled of $total files';
  }

  @override
  String fieldNotStorableIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Not saved to $count files that can\'t store it',
      one: 'Not saved to 1 file that can\'t store it',
    );
    return '$_temp0';
  }

  @override
  String filesNotUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files couldn\'t be updated:',
      one: '1 file couldn\'t be updated:',
    );
    return '$_temp0';
  }

  @override
  String skinNotValid(String name) {
    return '$name is not a skin.';
  }

  @override
  String skinLoadFailed(String name) {
    return '$name could not be loaded, so the skin was not changed. Please report a bug so it can be fixed.';
  }

  @override
  String get remoteLoginTitle => 'Sign in to network share';

  @override
  String remoteLoginPrompt(String server) {
    return 'Enter the name and password for $server:';
  }

  @override
  String remoteLoginSourcePrompt(String source, String server) {
    return 'The media source “$source” needs you to sign in. Enter the name and password for $server:';
  }

  @override
  String get shareUnencrypted =>
      'With HTTPS off, the password is sent unencrypted.';

  @override
  String remoteLoginFailed(String error) {
    return 'The server did not accept the sign-in: $error';
  }

  @override
  String get remoteLoginUser => 'Name';

  @override
  String get remoteLoginPassword => 'Password';

  @override
  String get remoteLoginSignIn => 'Sign in';

  @override
  String get buffering => 'Buffering...';

  @override
  String remoteBuffering(
    int percent,
    String speed,
    String elapsed,
    String remaining,
  ) {
    return 'Buffering $percent% - $speed/s - $elapsed elapsed, $remaining left';
  }

  @override
  String remoteBufferingUnknown(String received, String speed, String elapsed) {
    return 'Buffering $received - $speed/s - $elapsed elapsed';
  }

  @override
  String get libraryTypeNavidrome => 'Navidrome / Subsonic';

  @override
  String get libraryTypeSamba => 'Samba share';

  @override
  String get libraryTypePodcast => 'Podcast';

  @override
  String get libraryDescribeNavidrome =>
      'Music from your Navidrome or Subsonic server';

  @override
  String get libraryDescribeSoundCloud =>
      'Tracks and likes. Needs SoundCloud Pro';

  @override
  String get libraryDescribePlex => 'Music and videos from a Plex Media Server';

  @override
  String get libraryDescribeJellyfin =>
      'Music and videos from a Jellyfin server';

  @override
  String get libraryDescribePodcast => 'Subscribe by searching or by RSS feed';

  @override
  String get libraryDescribeSamba => 'A folder on a NAS or a Windows computer';

  @override
  String get libraryDescribeWebDav =>
      'A folder on a WebDAV server, such as Nextcloud';

  @override
  String get libraryDescribeAudiobookshelf =>
      'Podcasts and audiobooks from your server';

  @override
  String get startupRecoveryTitle => 'Amped didn\'t finish starting';

  @override
  String startupRecoveryMessage(String skin) {
    return 'The last start didn\'t finish, so Amped started with the Amped Classic skin. Your skin, $skin, and your settings haven\'t been changed.';
  }

  @override
  String get startupRecoveryResetHint =>
      'If it keeps failing, you can reset the skin\'s settings: its options, window sizes, layout and color theme choice. Color themes you made are kept. A reset can\'t be undone.';

  @override
  String get startupRecoveryReset => 'Reset skin and try';

  @override
  String get startupRecoveryRetry => 'Try my skin again';

  @override
  String get startupRecoveryKeep => 'Keep Amped Classic';

  @override
  String get recoverPlaylistTitle => 'Recover playlist?';

  @override
  String get recoverPlaylistMessage =>
      'Amped did not save your playlist last time. Recover the changes?';

  @override
  String get recoverPlaylistRecover => 'Recover';

  @override
  String get recoverPlaylistDiscard => 'Discard';

  @override
  String get libraryEditSource => 'Edit';

  @override
  String get libraryRemoveSource => 'Remove';

  @override
  String get mobileImportSkin => 'Import skin';

  @override
  String get mobileSkinNeedsDesktop =>
      'This skin only works in Amped for desktop. Phones and tablets show classic (.wsz) and Bamp skins.';

  @override
  String get mobileSkinNeedsDesktopTitle => 'Use the desktop app';

  @override
  String get mobileNotASkin => 'That file isn\'t a skin Amped can open.';

  @override
  String get mobileNotAvailable =>
      'This isn\'t available on phones and tablets yet.';

  @override
  String mobileUnsupportedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count files weren\'t added: their formats don\'t play on phones and tablets.',
      one: '1 file wasn\'t added: its format doesn\'t play on phones and tablets.',
    );
    return '$_temp0';
  }

  @override
  String get mobileFolderNotAdded => 'That folder couldn\'t be added.';

  @override
  String get mobileExitFullScreen => 'Exit full screen';

  @override
  String get mobileImportFailed => 'The file couldn\'t be added.';

  @override
  String get mobilePreferencesTitle => 'Preferences';

  @override
  String get mobileAddToPlaylist => 'Add to playlist';

  @override
  String get mobileSaveCopy => 'Save a copy';

  @override
  String get mobilePlaylistUnread => 'Could not read the playlist';

  @override
  String mobileTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String mobileAddedToPlaylist(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks added to the playlist',
      one: '1 track added to the playlist',
    );
    return '$_temp0';
  }

  @override
  String get mobileNotificationChannel => 'Playback';

  @override
  String get mobileSignInChannel => 'Sign-in needed';

  @override
  String mobileSignInNotice(String source) {
    return 'Sign in to $source to keep playing';
  }

  @override
  String mobileSignInChecking(String source) {
    return 'Checking the sign-in to $source…';
  }

  @override
  String mobileSignInUnreachable(String source) {
    return 'Can\'t reach $source. Press Play to try again.';
  }

  @override
  String get mobileRemoteSourcesHint =>
      'Music, podcasts and audiobooks from this device, your servers and online accounts. They appear in the Media Library.';

  @override
  String get mobileDescribePlex => 'Music from a Plex Media Server';

  @override
  String get mobileDescribeJellyfin => 'Music from a Jellyfin server';

  @override
  String get mobileRatingFailed => 'The server didn\'t save the rating.';

  @override
  String get mobilePlaylists => 'Playlists';

  @override
  String get mobileNoSavedPlaylists =>
      'No saved playlists yet. Save the current one from the playlist\'s List button or the Media Library\'s Playlists tab.';

  @override
  String get mobileImportPlaylist => 'Import file';

  @override
  String mobilePlaylistSaved(String name) {
    return 'Saved “$name”';
  }

  @override
  String get mobilePlaylistEmpty => 'The playlist is empty.';

  @override
  String get mobileNothingInPlaylist =>
      'Nothing in that playlist can be played on this device.';

  @override
  String mobileSkippedEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries couldn\'t be found on this device.',
      one: '1 entry couldn\'t be found on this device.',
    );
    return '$_temp0';
  }

  @override
  String get mobileAddMediaSource => 'Add a media source';

  @override
  String get mobileMediaSources => 'Media sources';

  @override
  String get mobileFolderSource => 'Folder on this device';

  @override
  String get mobileFolderSourceHint =>
      'Music and videos in a folder, kept up to date as it changes';

  @override
  String get mobileVideoFolder => 'Video folder';

  @override
  String get mobileVideoFolderHint =>
      'Videos in a folder you choose, played where they are';

  @override
  String get mobileAddVideoFolderRow => 'Add video folder...';

  @override
  String get mobileNoVideosInFolder =>
      'There\'s no video Amped can play in that folder.';

  @override
  String get mobileVideoFolderUnreachable =>
      'This folder can\'t be reached right now.';

  @override
  String get mobileMusicLibrary => 'Music library';

  @override
  String get mobileMusicLibraryHint => 'The songs in this device\'s Music app';

  @override
  String get mobileOnThisDevice => 'Music on this device';

  @override
  String get mobileAddSourceRow => 'Add source...';

  @override
  String get mobileAddFolderRow => 'Add folder...';

  @override
  String mobileRemoveFolderConfirm(String name) {
    return 'Remove $name from the Media Library? Its files stay on this device.';
  }

  @override
  String get mobileManageSources => 'Manage sources';

  @override
  String get mobileManageSourcesHint =>
      'Add, edit or remove where your music, podcasts and audiobooks come from';

  @override
  String get mobileMusicLibraryEmpty =>
      'There are no songs in this device\'s Music app yet.';

  @override
  String get mobileAllowMusic => 'Allow access to your music';

  @override
  String get mobileNeedsAccess =>
      'Amped needs permission to read your music and videos.';

  @override
  String get macSpeexUnsupported => 'macOS can\'t play Speex files.';

  @override
  String macFolderAccessNeeded(String folder) {
    return 'Amped isn\'t allowed to read \"$folder\". Allow it in System Settings > Privacy & Security > Files and Folders.';
  }

  @override
  String get mobileSettings => 'Settings';

  @override
  String get mobileNoMusicInFolder =>
      'There\'s no music Amped can play in that folder.';

  @override
  String get mobileFolderUnreadable =>
      'That folder can\'t be read. Pick one in this device\'s own storage.';

  @override
  String mobileFilesFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files couldn\'t be copied.',
      one: '1 file couldn\'t be copied.',
    );
    return '$_temp0';
  }

  @override
  String get mlTouchClose => 'Close';

  @override
  String get mobileSaveQueueEmpty =>
      'Nothing to save: the player\'s playlist is empty. Enqueue some tracks first.';

  @override
  String get mobileAddQueueEmpty =>
      'Nothing to add: the player\'s playlist is empty. Enqueue some tracks first.';

  @override
  String get mobileRemoveFromPlaylist => 'Remove from playlist';

  @override
  String get mobileMoveUp => 'Move up';

  @override
  String get mobileMoveDown => 'Move down';

  @override
  String get mobileImportVisPreset => 'Import Visualizer Preset (.ampvis)...';

  @override
  String mobilePresetAdded(String name) {
    return 'Added the preset \"$name\".';
  }

  @override
  String mobileNotAPreset(String file) {
    return '$file isn\'t a visualizer preset.';
  }

  @override
  String get mobilePresetFailed => 'Something went wrong with the preset file.';

  @override
  String visShareNamed(String name) {
    return 'Share $name';
  }

  @override
  String visSettingsFor(String name) {
    return 'Settings for $name';
  }

  @override
  String get mobileMenuGuideTitle => 'Getting started';

  @override
  String get mobileMenuGuideMessage => 'Tap this button to open the main menu.';

  @override
  String get mobileMainMenuButton => 'Open the main menu';

  @override
  String get mobileShowFeatureGuide => 'Show feature guide';

  @override
  String get mobileCast => 'Cast';

  @override
  String get mobileCastDimmed => 'Show Amped';

  @override
  String get mobileAirPlayUnavailable =>
      'AirPlay isn\'t available on this device.';

  @override
  String get mobileAirPlay => 'AirPlay';

  @override
  String get mobileMenuGuideDismiss => 'Got it';

  @override
  String mobileMenuGuideStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get mobileMenuGuideNext => 'Next';

  @override
  String get mobileMenuGuideSkip => 'Skip';

  @override
  String get mobileMenuGuideSpeed =>
      'Drag this slider to change the playback speed, from 0.5x to 3x. Double-tap it to go back to normal speed.';

  @override
  String get mobileMenuGuideNoSpeed =>
      'The current skin has no speed slider in its main window.';

  @override
  String get mobileMenuGuideMove =>
      'Touch and hold a window\'s title bar, then drag to reorder the windows.';

  @override
  String get mobileMenuGuideResize =>
      'Some windows, such as the playlist, have a resize grip in the bottom-right corner. Touch it, then drag to resize the window.';

  @override
  String get mobileMenuGuideNoCorner =>
      'The playlist has that corner while it is open and not shaded.';

  @override
  String get mobileMenuGuideShade =>
      'Double-tap a title bar to shade the window down to that bar, and again to bring it back. This works on the main window, equalizer and playlist.';

  @override
  String get mobileMenuGuideShaded =>
      'On a shaded window, double-tap near the left end of its bar.';

  @override
  String mobileFileInfoProgress(int current, int total) {
    return 'File Info ($current of $total)';
  }

  @override
  String get mobileFileInfoNext => 'Next';

  @override
  String get libraryMediaSources => 'Media Sources';

  @override
  String get librarySourcesSection => 'Sources';

  @override
  String get mediaLibraryPrefsHint =>
      'How the Media Library sorts and filters. It remembers what you pick there, and what you pick here changes it too.';

  @override
  String sourceNotAServer(String service) {
    return 'That is not a $service server.';
  }

  @override
  String get sourceNoAnswer => 'The server did not answer.';

  @override
  String sourceNoAnswerFrom(String service) {
    return '$service did not answer.';
  }

  @override
  String get sourceNoPodcastLibrary =>
      'The server has no library for podcasts.';

  @override
  String get sourceCannotSubscribe =>
      'That source can\'t subscribe to podcasts.';

  @override
  String get sourceNoAccessToken => 'The server sent no access token.';

  @override
  String sourceNoAccessTokenFrom(String service) {
    return '$service sent no access token.';
  }

  @override
  String get sourceRefusedCredentials =>
      'The server refused the sign-in. Check the client id and secret.';

  @override
  String sourceRefusedCredentialsBy(String service) {
    return '$service refused the client id or secret.';
  }

  @override
  String get sourceTokenRefused => 'The server refused the token.';

  @override
  String get sourceSignInRefused => 'The server refused the sign-in.';

  @override
  String sourceSignInRefusedBy(String service) {
    return '$service refused the sign-in.';
  }

  @override
  String get sourcePasswordRefused =>
      'The server refused the user name or password.';

  @override
  String get sourceReportedError => 'The server reported an error.';

  @override
  String sourceReportedErrorCode(String code) {
    return 'The server reported error $code.';
  }

  @override
  String get sourceWrongPin => 'Wrong PIN for that user.';

  @override
  String sourceNotFound(String service) {
    return 'Not found on $service.';
  }

  @override
  String sourceRateLimited(String service) {
    return '$service\'s rate limit was reached. Try again later.';
  }

  @override
  String get sourceTooManyRedirects =>
      'The server sent the request on too many times.';

  @override
  String get sourceUnexpectedRedirect =>
      'The server sent the request to a different host, which is refused.';

  @override
  String get sourceCannotStream => 'That track can\'t be streamed.';

  @override
  String get sourceNotAProfile => 'That is not a SoundCloud profile.';

  @override
  String get sourceNotAFeed => 'That is not a feed of episodes.';

  @override
  String sourceUnknownEpisode(String id) {
    return 'Unknown episode: $id';
  }

  @override
  String get sourceNotInLibrary => 'The item is not in the Plex library.';

  @override
  String get sourceNoSignInCode => 'plex.tv gave no sign-in code.';

  @override
  String get sourceNoUserToken => 'plex.tv gave no token for that user.';

  @override
  String get sourceSignInTookTooLong => 'The sign-in took too long.';

  @override
  String get sourceSignInExpired => 'The sign-in expired. Sign in again.';

  @override
  String get sourceCannotOpenBrowser => 'Could not open the browser.';

  @override
  String sourcePortInUse(String port) {
    return 'Port $port is in use, so the browser can\'t send the sign-in back.';
  }

  @override
  String sourceNoSavedPassword(String source) {
    return 'No saved password for $source.';
  }

  @override
  String get sourcePasswordStoreUnavailable =>
      'Amped can\'t use the system\'s password storage. Unlock it and try again.';

  @override
  String sourceRemoved(String location) {
    return 'The source of $location was removed.';
  }

  @override
  String sourceServerAnswered(String answer, String request) {
    String _temp0 = intl.Intl.selectLogic(request, {
      'none': 'The server answered $answer.',
      'other': 'The server answered $answer to $request.',
    });
    return '$_temp0';
  }

  @override
  String get sourceHintBadRequest =>
      'Check the address: its http or https, and its port. Behind a reverse proxy, the proxy may have refused the request.';

  @override
  String get sourceHintNotFound => 'Check the address; nothing is there.';

  @override
  String get sourceHintServerError =>
      'The server has a problem; try again later.';

  @override
  String get tagProblemUnsupportedFileType => 'Unsupported file type';

  @override
  String get tagProblemUnsupportedOggCodec => 'Unsupported Ogg codec';

  @override
  String get tagProblemUnusualOggLayout => 'Unusual Ogg header layout';

  @override
  String get tagProblemMultiplexedOgg =>
      'Multiplexed Ogg streams aren\'t supported';

  @override
  String get tagProblemOggBlockTooLarge => 'Block too large for Ogg FLAC';

  @override
  String get tagProblemFlacCommentsTooLarge => 'Comments too large for FLAC';

  @override
  String get tagProblemFlacPictureTooLarge => 'Picture too large for FLAC';

  @override
  String get tagProblemUnsupportedPictureType =>
      'The file can\'t hold this image type. Use a JPEG or PNG image';

  @override
  String get tagProblemUnsafeMp4Layout =>
      'This MP4 file can\'t be rewritten safely, so it was left unchanged';

  @override
  String sourceUnsupportedScheme(String scheme) {
    return 'Unsupported address scheme: $scheme';
  }

  @override
  String sourceNotAFile(String location) {
    return 'Not a file on a network share: $location';
  }

  @override
  String sourceFileNotFound(String path) {
    return '$path was not found.';
  }

  @override
  String sourceCannotConnect(String location, String reason) {
    return 'Could not connect to $location: $reason';
  }

  @override
  String get sourceCannotReadSong =>
      'The song can\'t be read from the library.';

  @override
  String get audioPreferencesHint =>
      'How music and other audio start, fade and play back.';

  @override
  String get mobilePreferencesJumpTo => 'Jump to a section';

  @override
  String get mobilePreferencesAudioSummary =>
      'Resuming, crossfade and time display';

  @override
  String get mobilePreferencesLibrarySummary =>
      'Media sources, sorting and filtering';

  @override
  String mlMenuDownload(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Download $count items',
      one: 'Download',
    );
    return '$_temp0';
  }

  @override
  String get mlMenuRemoveDownload => 'Remove download';

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get downloadsHint =>
      'Songs and episodes saved on this device for offline listening.';

  @override
  String downloadsManageSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items, $size',
      one: '1 item, $size',
      zero: 'Nothing saved yet',
    );
    return '$_temp0';
  }

  @override
  String get downloadsGroupTitle => 'Saved offline';

  @override
  String get downloadsManage => 'Manage downloads';

  @override
  String get fileInfoSource => 'Source';

  @override
  String get itemInfoTitle => 'Item information';

  @override
  String get itemInfoSourceLocal => 'Local file';

  @override
  String get itemInfoSourceStream => 'Internet stream';

  @override
  String get itemInfoSourceRss => 'RSS feed';

  @override
  String get itemInfoSourceUnknown => 'Unknown source';

  @override
  String itemInfoSourceNamed(String type, String name) {
    return '$type: $name';
  }

  @override
  String get itemInfoPrevious => 'Previous item';

  @override
  String get itemInfoNext => 'Next item';

  @override
  String itemInfoPosition(int position, int total) {
    return '$position of $total';
  }

  @override
  String get itemInfoCopy => 'Copy';

  @override
  String itemInfoCopied(String label) {
    return '$label copied';
  }

  @override
  String get itemInfoServer => 'Server';

  @override
  String viewItemInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View information for items...',
      one: 'View item information...',
    );
    return '$_temp0';
  }

  @override
  String viewEpisodeInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View information for episodes...',
      one: 'View episode information...',
    );
    return '$_temp0';
  }

  @override
  String get viewBookInfo => 'View audiobook information...';

  @override
  String viewMovieInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View information for movies...',
      one: 'View movie information...',
    );
    return '$_temp0';
  }

  @override
  String get viewShowInfo => 'View show information...';

  @override
  String get itemInfoEpisodes => 'Episodes';

  @override
  String get itemInfoDescription => 'Description';

  @override
  String skinStudioOpenFailed(String name) {
    return 'Could not open $name as a skin.';
  }

  @override
  String get skinStudioProjectFiles => 'Skin studio projects';

  @override
  String serverPlaylistAdded(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count tracks to $name',
      one: 'Added 1 track to $name',
    );
    return '$_temp0';
  }

  @override
  String serverPlaylistNothingAdded(String name) {
    return 'Nothing added to $name: its server does not have these tracks';
  }

  @override
  String serverPlaylistAddFailed(String name, String reason) {
    return 'Couldn\'t add to $name: $reason';
  }

  @override
  String get skinFilesGroup => 'Skin files';

  @override
  String get skinIconsLabel => 'Show skins as their icons';

  @override
  String get skinIconsHint =>
      'Your file manager may keep the old icons until you restart it.';

  @override
  String get homeWidgetGroup => 'Home widgets';

  @override
  String get homeWidgetStyle => 'Style';

  @override
  String get homeWidgetStyleAmped => 'Amped theme';

  @override
  String get homeWidgetStyleAmpedHint =>
      'Accent from the current skin, or Amped\'s own theme';

  @override
  String get homeWidgetStyleSkin => 'Skin';

  @override
  String get homeWidgetStyleSkinHint =>
      'Album art in the current skin\'s window frame';

  @override
  String get homeWidgetStyleSystem => 'System';

  @override
  String get homeWidgetStyleSystemHint => 'Your device\'s accent color';

  @override
  String get restoreWarningTitle => 'Restore this backup?';

  @override
  String get restoreWarningBody =>
      'Your settings, playlists, library records, skins and presets will be replaced. Anything added since this backup will be removed, though skins stay unless the backup holds all of them.';

  @override
  String get restoreWarningNext =>
      'Amped restores it the next time it opens. You\'ll need to sign in to your servers again.';

  @override
  String restoreWarningDetails(
    DateTime date,
    DateTime time,
    String version,
    String platform,
  ) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.jm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Backup from $dateString, $timeString · Amped $version on $platform';
  }

  @override
  String get restoreAction => 'Restore';

  @override
  String get restoreRestartTitle => 'Restart to finish restoring';

  @override
  String get restoreFailedTitle => 'Couldn’t restore';

  @override
  String get backupSaveFailedTitle => 'Couldn’t back up';

  @override
  String get restoreLater => 'Later';

  @override
  String get restoreQuit => 'Quit Amped';

  @override
  String get restoreRestartDesktop =>
      'Quit Amped and open it again to finish restoring. Changes you make before then will be replaced.';

  @override
  String get restoreRestartMobile =>
      'Close Amped and open it again to finish restoring. Changes you make before then will be replaced.';

  @override
  String get restoreDone => 'Backup restored';

  @override
  String get restoreSignIn => 'Sign in to your servers again.';

  @override
  String get restoreMissingPaths => 'These locations were not found:';

  @override
  String get restoreVideoFolders =>
      'Add these video folders again if they are missing:';

  @override
  String get restoreRolledBack =>
      'The backup could not be restored. Your previous setup is unchanged.';

  @override
  String get restoreNotPutBack =>
      'The backup could not be restored, and parts of your previous setup could not be put back. A copy of it is in this folder:';

  @override
  String get backupTooLarge =>
      'It is larger than the 512 MB Amped can restore.';

  @override
  String get backupTitle => 'Backup and restore';

  @override
  String get backupDamaged => 'This file is not a usable Amped backup.';

  @override
  String get backupNewer =>
      'This backup is from a newer version of Amped. Update Amped to restore it.';

  @override
  String get backupFailed => 'The backup could not be saved.';

  @override
  String get backupSaveTitle => 'Back up settings';

  @override
  String get backupOpenTitle => 'Restore a backup';

  @override
  String get backupFileType => 'Amped backup';
}
