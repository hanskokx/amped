import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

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

  /// The stable product name used in UI and native app metadata.
  ///
  /// In en, this message translates to:
  /// **'Amped'**
  String get appName;

  /// Title of the Playlist Editor window and the menu entry that shows or hides it.
  ///
  /// In en, this message translates to:
  /// **'Playlist Editor'**
  String get playlistEditor;

  /// Menu entry that opens the Preferences window. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Preferences...'**
  String get preferences;

  /// Label of the main menu opened from the app's skin button; the ellipsis follows the classic player menu.
  ///
  /// In en, this message translates to:
  /// **'Amped...'**
  String get menuAmped;

  /// Transport action and menu entry that starts playback of the current track.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// Menu entry that opens a file chooser to play a file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'File...'**
  String get file;

  /// Menu entry that asks for a URL to play. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'URL...'**
  String get url;

  /// Menu entry that opens a folder chooser to play a folder's contents. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Folder...'**
  String get folder;

  /// Top-level menu that lists installed skins and skin tools.
  ///
  /// In en, this message translates to:
  /// **'Skins'**
  String get skins;

  /// Top-level menu holding player options such as always on top and doublesize mode.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get options;

  /// Top-level menu holding the playback controls and modes.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playback;

  /// Transport action and menu entry that jumps to the previous track.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// Transport action and menu entry that pauses or resumes playback.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Transport action and menu entry that stops playback.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// Transport action and menu entry that jumps to the next track.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// Shown at the top of the system tray menu, in place of the track title, when no track is loaded.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get nothingPlaying;

  /// Preferences checkbox: whether the system tray menu starts with the current track and the playback controls.
  ///
  /// In en, this message translates to:
  /// **'Show a mini-player at the top of the tray menu'**
  String get trayMiniPlayerShow;

  /// Preferences checkbox, under the tray mini-player option: whether the track's cover is shown in the tray menu.
  ///
  /// In en, this message translates to:
  /// **'Show album art'**
  String get trayMiniPlayerArtwork;

  /// Preferences checkbox, under the tray mini-player option: whether the elapsed time and progress bar are shown in the tray menu.
  ///
  /// In en, this message translates to:
  /// **'Show playback progress'**
  String get trayMiniPlayerProgress;

  /// Menu entry that plays a random track from the playlist.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get random;

  /// Fullscreen video control that resumes a paused video.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get videoPlay;

  /// Fullscreen video control that jumps 10 seconds back.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get videoBack10;

  /// Fullscreen video control that jumps 10 seconds forward.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get videoForward10;

  /// Fullscreen video control that picks the audio track.
  ///
  /// In en, this message translates to:
  /// **'Audio track'**
  String get videoAudio;

  /// Badge under a subtitle track the player cannot display.
  ///
  /// In en, this message translates to:
  /// **'Unsupported'**
  String get videoTrackUnsupported;

  /// Video window menu entry that keeps just the Video window above the other windows.
  ///
  /// In en, this message translates to:
  /// **'Always on top (Video only)'**
  String get alwaysOnTopVideoOnly;

  /// Fullscreen video control that picks the subtitle track.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get videoSubtitles;

  /// Subtitle picker entry that shows no subtitles.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get videoSubtitlesOff;

  /// Subtitle picker entry for a track the file gives no name or language.
  ///
  /// In en, this message translates to:
  /// **'Track {number}'**
  String videoSubtitleTrack(int number);

  /// Video control that opens the list of Chromecasts to play the video on.
  ///
  /// In en, this message translates to:
  /// **'Cast to a device'**
  String get videoCast;

  /// Cast list entry shown while Chromecasts are looked for and none is found yet.
  ///
  /// In en, this message translates to:
  /// **'Looking for devices…'**
  String get videoCastSearching;

  /// Cast list entry shown when the search found no Chromecast.
  ///
  /// In en, this message translates to:
  /// **'No Chromecast found'**
  String get videoCastNone;

  /// Cast list entry that looks for Chromecasts again.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get videoCastSearchAgain;

  /// Cast list entry that brings the video back to this computer.
  ///
  /// In en, this message translates to:
  /// **'Stop casting'**
  String get videoCastStop;

  /// Cast list heading while the video plays on a device. {device} is its name.
  ///
  /// In en, this message translates to:
  /// **'Casting to {device}'**
  String videoCastingTo(String device);

  /// Cast list message for a video in a format the devices can't play (Matroska, for one).
  ///
  /// In en, this message translates to:
  /// **'This kind of video can\'t be cast'**
  String get videoCastUnsupported;

  /// Cast list message when the video could not be played on the chosen device.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t cast to the device'**
  String get videoCastFailed;

  /// Fullscreen video control that leaves fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get videoExitFullscreen;

  /// Fullscreen video volume slider.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get videoVolume;

  /// Fullscreen video progress bar.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get videoPosition;

  /// Menu entry that shows the video or visualization fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get fullscreen;

  /// Title of the visualizer view and its menu entry.
  ///
  /// In en, this message translates to:
  /// **'Visualizer'**
  String get visualizerTitle;

  /// Toggle for repeating the playlist when it reaches the end.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// Toggle for playing the playlist in random order.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffle;

  /// Menu entry that quits the app (Windows and Linux wording; macOS uses Quit).
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// Option to show elapsed time in the main window's time display.
  ///
  /// In en, this message translates to:
  /// **'Time elapsed'**
  String get timeElapsed;

  /// Option to show remaining time in the main window's time display.
  ///
  /// In en, this message translates to:
  /// **'Time remaining'**
  String get timeRemaining;

  /// Option that keeps the player windows above other applications.
  ///
  /// In en, this message translates to:
  /// **'Always On Top'**
  String get alwaysOnTop;

  /// Menu entry that toggles the now-playing notification shown when the track changes.
  ///
  /// In en, this message translates to:
  /// **'Playback Notifications'**
  String get playbackNotifications;

  /// Preferences toggle: whether Amped shows playback notifications at all.
  ///
  /// In en, this message translates to:
  /// **'Show notifications'**
  String get notificationsShow;

  /// Preference that sends playback notifications through the operating system instead of drawing them in-app.
  ///
  /// In en, this message translates to:
  /// **'Use System Notifications'**
  String get nativeNotifications;

  /// Option that scales the player windows to twice their size. Named after the classic player's feature.
  ///
  /// In en, this message translates to:
  /// **'Doublesize mode'**
  String get doubleSizeMode;

  /// Menu entry that collapses the main window to a narrow title strip.
  ///
  /// In en, this message translates to:
  /// **'Main Window Shade'**
  String get mainWindowShade;

  /// Menu entry that opens the skin browser. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Skin Browser...'**
  String get skinBrowser;

  /// Menu that lists the color themes of the active modern skin.
  ///
  /// In en, this message translates to:
  /// **'Color Themes'**
  String get colorThemes;

  /// Option that applies the chosen color theme to every skin that has a theme of the same name.
  ///
  /// In en, this message translates to:
  /// **'Share Between Skins'**
  String get shareColorThemes;

  /// Menu holding skin options for the active modern skin.
  ///
  /// In en, this message translates to:
  /// **'Skin'**
  String get skinMenu;

  /// Menu entry that opens the online skin browser. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Online Skin Browser...'**
  String get onlineSkinBrowser;

  /// Placeholder in the search field of the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Search the skin collection'**
  String get skinBrowserSearchHint;

  /// Button that downloads the previewed skin and installs it.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get skinBrowserInstall;

  /// Tooltip of the button that shows the previous skin in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Previous skin'**
  String get skinBrowserPrevious;

  /// Tooltip of the button that shows the next skin in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Next skin'**
  String get skinBrowserNext;

  /// Label shown on a skin in the online browser that is already installed.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get skinBrowserInstalled;

  /// Message shown when a search in the online skin browser finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No skins found.'**
  String get skinBrowserNoResults;

  /// Message shown when the online skin library can't be reached. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the skin library: {error}'**
  String skinBrowserError(String error);

  /// Tooltip of the button that picks the order of the skins in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get skinBrowserSort;

  /// Button in the large preview of the online skin browser that downloads the skin and makes it the active skin.
  ///
  /// In en, this message translates to:
  /// **'Download and use'**
  String get skinBrowserUse;

  /// Label of the preview's button while a skin downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloading...'**
  String get skinBrowserDownloading;

  /// Tooltip of the button that empties the search field of the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get skinBrowserClear;

  /// Message shown after a skin from the online browser is downloaded and made the active skin. {name} is the skin's name.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your skin'**
  String skinBrowserApplied(String name);

  /// Sort order of the online skin browser: the most downloaded skins first.
  ///
  /// In en, this message translates to:
  /// **'Most downloaded'**
  String get skinSortPopular;

  /// Sort order of the online skin browser: the most recently added skins first.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get skinSortNewest;

  /// Sort order of the online skin browser: skins in a shuffled order.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get skinSortRandom;

  /// Button that retries loading the online skin library after a failure.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get skinBrowserRetry;

  /// Credit and disclaimer naming the source of the online skins and stating they are third-party content, provided as is, without responsibility. It contains the text of skinBrowserCreditLink, which is shown as a link.
  ///
  /// In en, this message translates to:
  /// **'Skins are third-party content from archive.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.'**
  String get skinBrowserCredit;

  /// The part of the credit line that is a link to the skin collection's page. It must appear in skinBrowserCredit exactly.
  ///
  /// In en, this message translates to:
  /// **'archive.org'**
  String get skinBrowserCreditLink;

  /// Top-level menu that shows or hides the player windows.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get windows;

  /// Submenu listing the layouts (window modes) a modern skin's main window can take, to switch between them.
  ///
  /// In en, this message translates to:
  /// **'Layouts'**
  String get skinLayouts;

  /// Name of the Equalizer window and its menu entry.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get equalizer;

  /// Name of the Video window and its menu entry.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get video;

  /// Name of the Media Library window in menus.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// Name of the Visualization window and its menu entry.
  ///
  /// In en, this message translates to:
  /// **'Visualization'**
  String get visualization;

  /// Menu entry that opens settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Menu entry that collapses the focused window to a narrow title strip.
  ///
  /// In en, this message translates to:
  /// **'Window Shade'**
  String get windowShade;

  /// Menu entry that quits the app.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get quit;

  /// Equalizer preset menu entry that loads a preset.
  ///
  /// In en, this message translates to:
  /// **'Load'**
  String get load;

  /// Equalizer preset menu entry that saves a preset.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Equalizer preset menu entry that deletes a preset.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Menu entry that opens the equalizer preset submenu. The trailing ellipsis follows the classic player menu.
  ///
  /// In en, this message translates to:
  /// **'Preset...'**
  String get preset;

  /// Menu entry for presets that load automatically for matching tracks.
  ///
  /// In en, this message translates to:
  /// **'Auto-load preset...'**
  String get autoLoadPreset;

  /// Menu entry that imports equalizer presets from an .eqf file.
  ///
  /// In en, this message translates to:
  /// **'From EQF...'**
  String get fromEqf;

  /// Menu entry that exports equalizer presets to an .eqf file.
  ///
  /// In en, this message translates to:
  /// **'To EQF...'**
  String get toEqf;

  /// Button that resets the equalizer sliders to their defaults.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// Playlist context-menu entry that plays the selected items.
  ///
  /// In en, this message translates to:
  /// **'Play item(s)'**
  String get playItems;

  /// Playlist context-menu entry that removes the selected items from the playlist.
  ///
  /// In en, this message translates to:
  /// **'Remove item(s)'**
  String get removeItems;

  /// Playlist context-menu entry that removes every item except the selected ones.
  ///
  /// In en, this message translates to:
  /// **'Crop files'**
  String get cropFiles;

  /// Playlist context-menu entry that edits the tags of the selected files.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata for selection...'**
  String get editMetadata;

  /// Playlist context-menu entry that opens the file info dialog for the selected item.
  ///
  /// In en, this message translates to:
  /// **'View file info...'**
  String get viewFileInfo;

  /// Title for the playlist entry editor and context-menu group.
  ///
  /// In en, this message translates to:
  /// **'Playlist entry'**
  String get playlistEntry;

  /// Playlist context-menu entry that adds the selected items to bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmark item(s)'**
  String get bookmarkItems;

  /// Playlist context-menu submenu for rating the selected items.
  ///
  /// In en, this message translates to:
  /// **'Rate items'**
  String get rateItems;

  /// Entry in the rating menu that clears an item's rating.
  ///
  /// In en, this message translates to:
  /// **'No rating'**
  String get noRating;

  /// Playlist context-menu entry that reveals the selected item's folder in the file manager.
  ///
  /// In en, this message translates to:
  /// **'Explore item(s) folder'**
  String get exploreItemsFolder;

  /// Playlist menu entry that adds files. The '(s)' follows the classic player's wording for one or more.
  ///
  /// In en, this message translates to:
  /// **'Add file(s)'**
  String get addFiles;

  /// Playlist menu entry that adds the contents of a folder.
  ///
  /// In en, this message translates to:
  /// **'Add folder'**
  String get addFolder;

  /// Playlist menu entry that adds a URL.
  ///
  /// In en, this message translates to:
  /// **'Add URL'**
  String get addUrl;

  /// Playlist menu entry that removes the selected items.
  ///
  /// In en, this message translates to:
  /// **'Remove selected'**
  String get removeSelected;

  /// Playlist menu entry that keeps only the selected items.
  ///
  /// In en, this message translates to:
  /// **'Crop selected'**
  String get cropSelected;

  /// Playlist menu entry that removes every item.
  ///
  /// In en, this message translates to:
  /// **'Clear playlist'**
  String get clearPlaylist;

  /// Playlist menu entry that opens the remove submenu. The trailing ellipsis follows the classic player menu.
  ///
  /// In en, this message translates to:
  /// **'Remove...'**
  String get remove;

  /// Confirmation button of a removal dialog.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeAction;

  /// Button that dismisses a dialog without making changes.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Button in the tag lookup dialog that repeats a failed lookup.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get tagLookupRetry;

  /// Privacy notice in the tag lookup dialog. It lists exactly what is sent to AcoustID and MusicBrainz.
  ///
  /// In en, this message translates to:
  /// **'Looking up a song sends its fingerprint and length to AcoustID and the matching recording\'s ID to MusicBrainz. Nothing else about you or your files is sent.'**
  String get tagLookupPrivacy;

  /// Playlist menu entry that removes items whose files no longer exist.
  ///
  /// In en, this message translates to:
  /// **'Remove missing files from playlist'**
  String get removeMissingFiles;

  /// Playlist menu entry that deletes the selected files from disk, not just from the playlist.
  ///
  /// In en, this message translates to:
  /// **'Physically remove selected file(s)'**
  String get physicallyRemoveFiles;

  /// Playlist menu entry that selects every item.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// Playlist menu entry that clears the selection.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get selectNone;

  /// Playlist menu entry that selects what is unselected and the reverse.
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get invertSelection;

  /// Label of the Sort button and menu in the playlist editor.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// Label of the Misc button and menu in the playlist editor.
  ///
  /// In en, this message translates to:
  /// **'Misc'**
  String get misc;

  /// Playlist menu entry that sorts the list by track title.
  ///
  /// In en, this message translates to:
  /// **'Sort list by title'**
  String get sortByTitle;

  /// Playlist menu entry that sorts the list by file name.
  ///
  /// In en, this message translates to:
  /// **'Sort list by filename'**
  String get sortByFilename;

  /// Playlist menu entry that sorts the list by folder path, then file name.
  ///
  /// In en, this message translates to:
  /// **'Sort list by path and filename'**
  String get sortByPath;

  /// Playlist menu entry that sorts the list by artist.
  ///
  /// In en, this message translates to:
  /// **'Sort list by artist'**
  String get sortByArtist;

  /// Playlist menu entry that sorts the list by album.
  ///
  /// In en, this message translates to:
  /// **'Sort list by album'**
  String get sortByAlbum;

  /// Playlist menu entry that sorts the list by artist, then album.
  ///
  /// In en, this message translates to:
  /// **'Sort list by artist and album'**
  String get sortByArtistAlbum;

  /// Playlist menu entry that reverses the order of the list.
  ///
  /// In en, this message translates to:
  /// **'Reverse list'**
  String get reverseList;

  /// Playlist menu entry that shuffles the order of the list.
  ///
  /// In en, this message translates to:
  /// **'Randomize list'**
  String get randomizeList;

  /// Status message shown while the playlist is being sorted.
  ///
  /// In en, this message translates to:
  /// **'Sorting playlist...'**
  String get sortingPlaylist;

  /// Status message shown while the playlist is sorted and file tags are read. {done} of {total} files are read so far.
  ///
  /// In en, this message translates to:
  /// **'Sorting playlist: reading tags {done}/{total}'**
  String sortingReadingTags(int done, int total);

  /// Name of the file info dialog used in menus.
  ///
  /// In en, this message translates to:
  /// **'File info'**
  String get fileInfo;

  /// Menu entry that opens the file info dialog. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'File info...'**
  String get fileInfoEllipsis;

  /// Menu entry that opens the playlist entry editor. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Playlist entry...'**
  String get playlistEntryEllipsis;

  /// Playlist menu entry that writes the playlist as an HTML page.
  ///
  /// In en, this message translates to:
  /// **'Generate HTML playlist'**
  String get generateHtmlPlaylist;

  /// Playlist menu entry that re-reads tags and rebuilds the displayed titles of the selected items.
  ///
  /// In en, this message translates to:
  /// **'Rebuild titles on selection'**
  String get rebuildTitles;

  /// Menu entry that opens a playlist file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Open playlist...'**
  String get openPlaylist;

  /// Menu entry that saves the playlist to a file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Save playlist...'**
  String get savePlaylist;

  /// Menu entry that clears the playlist to start a new one.
  ///
  /// In en, this message translates to:
  /// **'New playlist (clear)'**
  String get newPlaylist;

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

  /// Title of the dialog for adding media folders to the library.
  ///
  /// In en, this message translates to:
  /// **'Add media to Library'**
  String get mlAddMediaTitle;

  /// Preferences page for the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get mediaLibraryPreferences;

  /// Heading of the list of folders that are watched for audio files to add to the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Watch folders'**
  String get watchFolders;

  /// Explains what watch folders do.
  ///
  /// In en, this message translates to:
  /// **'Audio files in these folders are added to the Local source, and removed from it again when they are deleted.'**
  String get watchFoldersHint;

  /// Shown when the list of watch folders is empty.
  ///
  /// In en, this message translates to:
  /// **'No folders are watched.'**
  String get watchFoldersEmpty;

  /// Title of the dialog for picking a folder to watch.
  ///
  /// In en, this message translates to:
  /// **'Watch folder'**
  String get watchFoldersAddTitle;

  /// Button that picks a folder to watch.
  ///
  /// In en, this message translates to:
  /// **'Add...'**
  String get watchFoldersAdd;

  /// Tooltip of the button that removes a folder from the watch folders.
  ///
  /// In en, this message translates to:
  /// **'Stop watching'**
  String get watchFoldersRemove;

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

  /// First entry of the artist list in the Media Library; selecting it shows every artist.
  ///
  /// In en, this message translates to:
  /// **'All Artists'**
  String get mlAllArtists;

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

  /// Heading of the episode number column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'#'**
  String get mlColumnNumber;

  /// Title of the notification that says a podcast has new episodes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{New episode} other{{count} new episodes}}'**
  String newEpisodeTitle(int count);

  /// A line of the new-episode notification: the podcast, then the episode's title.
  ///
  /// In en, this message translates to:
  /// **'{podcast}: {episode}'**
  String newEpisodeLine(String podcast, String episode);

  /// Last line of the new-episode notification when there are more episodes than it lists.
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String newEpisodeMore(int count);

  /// Heading of the box of a source's settings about when it is looked at again.
  ///
  /// In en, this message translates to:
  /// **'Refresh settings'**
  String get sourceRefreshSettingsTitle;

  /// Heading of the box of a podcast source's settings about playing episodes.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get sourcePlaybackSettingsTitle;

  /// Heading of the refresh settings that apply when Amped starts.
  ///
  /// In en, this message translates to:
  /// **'Startup'**
  String get sourceRefreshGroupStartup;

  /// Heading of the refresh settings that apply when Amped isn't open (Android and iOS).
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get sourceRefreshGroupBackground;

  /// Heading of the refresh settings that apply while Amped is running.
  ///
  /// In en, this message translates to:
  /// **'In-app'**
  String get sourceRefreshGroupInApp;

  /// Added to the explanation of a refresh switch for a source of podcast episodes. Starts with a space.
  ///
  /// In en, this message translates to:
  /// **' New episodes are announced.'**
  String get sourceRefreshNewEpisodes;

  /// Switch in a source's settings.
  ///
  /// In en, this message translates to:
  /// **'Refresh at startup'**
  String get sourceRefreshAtStartup;

  /// Explains the refresh at startup switch.
  ///
  /// In en, this message translates to:
  /// **'Looks at the source once each time Amped starts.'**
  String get sourceRefreshAtStartupHint;

  /// Switch in a source's settings (Android and iOS).
  ///
  /// In en, this message translates to:
  /// **'Refresh automatically in the background'**
  String get sourceRefreshInBackground;

  /// Explains that on a phone the background refresh is run by the system even when the app is closed.
  ///
  /// In en, this message translates to:
  /// **'Looks at the source even when Amped isn\'t open, about every 15 minutes unless you chose another interval. The system picks the exact time, so it can be later.'**
  String get sourceRefreshBackgroundMobileHint;

  /// Switch in a source's settings.
  ///
  /// In en, this message translates to:
  /// **'Refresh while Amped is running'**
  String get sourceRefreshWhileRunning;

  /// Explains the refresh while running switch.
  ///
  /// In en, this message translates to:
  /// **'Looks at the source again at the chosen interval.'**
  String get sourceRefreshWhileRunningHint;

  /// Label of the choice of how often a source is refreshed.
  ///
  /// In en, this message translates to:
  /// **'Refresh every'**
  String get sourceRefreshEvery;

  /// Label of the choice of how long after Amped starts a source is first refreshed.
  ///
  /// In en, this message translates to:
  /// **'First refresh after starting'**
  String get sourceRefreshFirst;

  /// Label of the choice of how an episode is judged to be played.
  ///
  /// In en, this message translates to:
  /// **'Count as played'**
  String get sourceCompletedMode;

  /// Label of the choice of how much of an episode must be played for it to count as played.
  ///
  /// In en, this message translates to:
  /// **'Percentage played'**
  String get sourceCompletedPercentLabel;

  /// Label of the choice of how little time may be left of an episode for it to count as played.
  ///
  /// In en, this message translates to:
  /// **'Time left'**
  String get sourceCompletedRemainingLabel;

  /// Tooltip of the button that copies the redirect address of a SoundCloud browser sign-in.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get sourceCopy;

  /// Shown after something was copied to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get sourceCopied;

  /// Tooltip of the button that shows what was typed in a password field.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get sourcePasswordShow;

  /// Tooltip of the button that hides what was typed in a password field.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get sourcePasswordHide;

  /// Choice: an episode counts as played once this share of it was heard.
  ///
  /// In en, this message translates to:
  /// **'From a percentage played'**
  String get sourceCompletedPercent;

  /// Choice: an episode counts as played once no more than this much time of it is left.
  ///
  /// In en, this message translates to:
  /// **'When this much is left'**
  String get sourceCompletedRemaining;

  /// Explains when an episode counts as played.
  ///
  /// In en, this message translates to:
  /// **'Played episodes are left out of the number of new episodes, and are not offered for resuming.'**
  String get sourceCompletedHint;

  /// A percentage.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String percentValue(int percent);

  /// A length of time in hours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String durationHours(int count);

  /// A length of time in minutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String durationMinutes(int count);

  /// A length of time in seconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second} other{{count} seconds}}'**
  String durationSeconds(int count);

  /// Title of the window that shows a picture from the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get artworkTitle;

  /// Heading of the panel with the picture and description of a podcast or episode in the Media Library's podcast view; clicking it folds the panel away or shows it again.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get mlDetails;

  /// Heading of the title column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get mlColumnTitle;

  /// Heading of the artist column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get mlColumnArtist;

  /// Heading of the album column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get mlColumnAlbum;

  /// Heading of the genre column in the Media Library's list of music.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get mlColumnGenre;

  /// Heading of the Media Library's source tree section with the audiobooks of servers.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get mlSectionAudiobooks;

  /// First entry of the book list in the Media Library's audiobook view; selecting it shows the parts of every book.
  ///
  /// In en, this message translates to:
  /// **'All Audiobooks'**
  String get mlAllAudiobooks;

  /// Heading of the column with the audiobook a part belongs to.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get mlColumnBook;

  /// Heading of the column with how many albums an artist has, in the Media Library's split panels.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get mlColumnAlbums;

  /// Heading of the column with how many tracks an artist or album has, in the Media Library's split panels.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get mlColumnTracks;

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

  /// Heading of the column with the stars the user gave a song, video or episode, in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get mlColumnRating;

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

  /// Tooltip of the Media Library button that shows the tracks with no artists or albums beside them.
  ///
  /// In en, this message translates to:
  /// **'Tracks only'**
  String get mlLayoutTracks;

  /// Tooltip of the Media Library button that lists the artists, then the albums of the artist picked, then the tracks of the album picked.
  ///
  /// In en, this message translates to:
  /// **'Artists, then albums, then tracks'**
  String get mlLayoutDrill;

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

  /// Heading of the authors panel of the Media Library's audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get mlColumnAuthor;

  /// Heading of the series panel of the Media Library's audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get mlColumnSeries;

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

  /// Heading of the column with the year an album or book came out, in the Media Library's panels.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get mlColumnYear;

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

  /// Heading of the release date column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get mlColumnPublished;

  /// Heading of the duration column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get mlColumnLength;

  /// Heading of the column with how much of an episode was played, in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Played'**
  String get mlColumnProgress;

  /// Preferences switch: continue a podcast episode or audiobook where it was left off without asking.
  ///
  /// In en, this message translates to:
  /// **'Resume podcasts and audiobooks automatically'**
  String get autoResume;

  /// Hint under the switch that resumes podcasts and audiobooks automatically.
  ///
  /// In en, this message translates to:
  /// **'When off, Amped asks before continuing where you left off.'**
  String get autoResumeHint;

  /// System tray menu item that brings the player's windows back after they were hidden.
  ///
  /// In en, this message translates to:
  /// **'Show Amped'**
  String get trayShowAmped;

  /// System tray menu item that hides the player's windows and leaves it running in the tray.
  ///
  /// In en, this message translates to:
  /// **'Hide Amped'**
  String get trayHideAmped;

  /// Name of the Preferences page with the system tray options.
  ///
  /// In en, this message translates to:
  /// **'System Tray'**
  String get systemTrayPreferences;

  /// Explanation at the top of the System Tray preferences page.
  ///
  /// In en, this message translates to:
  /// **'Choose what happens when you close the main window. Amped can stay in the tray, playing, and come back from its menu.'**
  String get systemTrayHint;

  /// System Tray preference, macOS: show a tray icon and keep the Dock icon.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (keep Dock icon)'**
  String get trayModeKeepDock;

  /// System Tray preference, Windows and Linux: show a tray icon and keep the taskbar entry while the windows are showing.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (keep taskbar entry)'**
  String get trayModeKeepTaskbar;

  /// System Tray preference, Windows and Linux: show a tray icon and keep the windows off the taskbar.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (hide taskbar entry)'**
  String get trayModeHideTaskbar;

  /// Explanation under the keep-Dock-icon tray mode on macOS.
  ///
  /// In en, this message translates to:
  /// **'Closing the main window hides Amped to the menu bar and keeps playing. The Dock icon stays.'**
  String get trayModeKeepDockHint;

  /// Explanation under the keep-taskbar-entry tray mode on Windows and Linux.
  ///
  /// In en, this message translates to:
  /// **'Closing the main window hides Amped to the tray and keeps playing. It has a taskbar entry while its windows are showing.'**
  String get trayModeKeepTaskbarHint;

  /// Explanation under the no-tray mode.
  ///
  /// In en, this message translates to:
  /// **'No tray icon. Closing the main window quits Amped.'**
  String get trayModeOffHint;

  /// Explanation under the hide-Dock-icon tray mode on macOS.
  ///
  /// In en, this message translates to:
  /// **'Amped lives in the menu bar only, with no Dock icon. Closing the main window hides it there.'**
  String get trayModeHideDockHint;

  /// Explanation under the hide-taskbar-entry tray mode on Windows and Linux.
  ///
  /// In en, this message translates to:
  /// **'Amped lives in the tray only, and its windows stay off the taskbar. Closing the main window hides it there.'**
  String get trayModeHideTaskbarHint;

  /// Heading above the options for what the tray menu shows.
  ///
  /// In en, this message translates to:
  /// **'Tray menu'**
  String get trayMenuSection;

  /// Heading above the tray mode options on the System Tray preferences page.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get trayBehaviorSection;

  /// Shown on the System Tray preferences page when the desktop has no tray to put an icon in.
  ///
  /// In en, this message translates to:
  /// **'No system tray was found on this desktop, so Amped is not using one. Closing the main window quits.'**
  String get trayMissing;

  /// System Tray preference: no tray icon, and closing the main window quits.
  ///
  /// In en, this message translates to:
  /// **'Do not use system tray'**
  String get trayModeOff;

  /// System Tray preference, macOS: show a tray icon and remove the Dock icon.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (hide Dock icon)'**
  String get trayModeHideDock;

  /// Name of the Preferences page with the audio options: resuming podcasts and audiobooks, crossfade and the time display.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get audio;

  /// Heading of the group of resume settings on the Audio preferences page, and of the Media Library's section for podcasts and audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks and Podcasts'**
  String get audiobooksAndPodcasts;

  /// Preferences switch: fade a track out while the next one fades in.
  ///
  /// In en, this message translates to:
  /// **'Crossfade between tracks'**
  String get crossfade;

  /// Heading of the group of playback options on the Audio preferences page.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playbackPreferences;

  /// Title of the window that asks whether to continue a podcast episode where it was left off.
  ///
  /// In en, this message translates to:
  /// **'Resume playback'**
  String get resumeTitle;

  /// Question of the resume window.
  ///
  /// In en, this message translates to:
  /// **'You stopped \"{title}\" at {position}. Resume from there?'**
  String resumePrompt(String title, String position);

  /// Button of the resume window that continues from where the episode was left off.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resumeContinue;

  /// Button of the resume window that plays the episode from its beginning.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get resumeStartOver;

  /// Heading of the Media Library's source tree section with the saved playlists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get mlSectionPlaylists;

  /// Heading of the Media Library's source tree section with the play statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get mlSectionStatistics;

  /// Media Library source that lists the songs played most often.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get mlStatsMostPlayed;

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

  /// Media Library source tree entry that creates an empty playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist...'**
  String get mlNewPlaylistRow;

  /// Title of the dialog that asks for the name of a new playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get mlNewPlaylistTitle;

  /// The name of a duplicated saved playlist. {name} is the original's name.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String mlPlaylistCopyName(String name);

  /// Saved playlist context menu entry that makes a copy of the playlist.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get mlMenuDuplicatePlaylist;

  /// Saved playlist context menu entry that opens the star ratings to give the playlist.
  ///
  /// In en, this message translates to:
  /// **'Rate playlist'**
  String get mlMenuRatePlaylist;

  /// Media Library context menu submenu that adds the selected tracks to a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get mlMenuAddToPlaylist;

  /// Entry of the Add to playlist submenu that asks for a name and saves the selected tracks as a new playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist...'**
  String get mlMenuNewPlaylist;

  /// Row under the saved playlists in the Media Library's source tree; saves the player's playlist as a new saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save current playlist...'**
  String get mlSavePlaylistRow;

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

  /// Title of the prompt for the name of a new saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save playlist'**
  String get mlSavePlaylistTitle;

  /// Text of the prompt for the name of a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Name of the playlist:'**
  String get mlPlaylistNamePrompt;

  /// Name suggested for a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get mlPlaylistDefaultName;

  /// Title of the prompt for the new name of a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get mlRenamePlaylistTitle;

  /// Context menu item of a saved playlist in the Media Library that renames it.
  ///
  /// In en, this message translates to:
  /// **'Rename...'**
  String get mlMenuRenamePlaylist;

  /// Context menu item of a saved playlist in the Media Library that writes it to a file.
  ///
  /// In en, this message translates to:
  /// **'Export...'**
  String get mlMenuExportPlaylist;

  /// Context menu item of a saved playlist in the Media Library that deletes it.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get mlMenuDeletePlaylist;

  /// Title of the file dialog that exports a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Export playlist'**
  String get mlExportPlaylistTitle;

  /// Title of the file dialog that picks playlist files to import.
  ///
  /// In en, this message translates to:
  /// **'Import playlists'**
  String get mlImportPlaylistTitle;

  /// Button in the Media Library that saves the player's playlist as a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save current playlist'**
  String get mlSavePlaylistButton;

  /// Name of the source in the Media Library's source tree that holds the music added from this computer.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get mlSourceLocal;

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

  /// Media Library source under Videos: the movies of the server {name}.
  ///
  /// In en, this message translates to:
  /// **'{name} - Movies'**
  String mlSourceMovies(String name);

  /// Media Library source under Videos: the TV shows of the server {name}.
  ///
  /// In en, this message translates to:
  /// **'{name} - TV shows'**
  String mlSourceShows(String name);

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

  /// Name of the source in the Media Library that lists the music, podcasts or audiobooks of all sources, shown when there is more than one source.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mlSourceAll;

  /// Title of the dialog that asks which source to use for an item that more than one source has, when playing, adding to the playlist or downloading.
  ///
  /// In en, this message translates to:
  /// **'Choose a source'**
  String get sourceChoiceTitle;

  /// Body of the source choice dialog, under the item's title and artist.
  ///
  /// In en, this message translates to:
  /// **'More than one source has this. Which copy do you want?'**
  String get sourceChoiceMessage;

  /// Badge in the source choice dialog on the copy with the highest bitrate or sample rate.
  ///
  /// In en, this message translates to:
  /// **'Best quality'**
  String get sourceChoiceBest;

  /// What the source choice dialog calls the local library, under its name, where a server shows its kind.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get sourceChoiceThisDevice;

  /// Shown in the source choice dialog for a copy whose source did not report its bitrate or sample rate.
  ///
  /// In en, this message translates to:
  /// **'No quality details'**
  String get sourceChoiceNoDetails;

  /// A bitrate in the source choice dialog, in kilobits per second.
  ///
  /// In en, this message translates to:
  /// **'{value} kbps'**
  String sourceChoiceKbps(int value);

  /// A sample rate in the source choice dialog, in kilohertz, such as 44.1.
  ///
  /// In en, this message translates to:
  /// **'{value} kHz'**
  String sourceChoiceKhz(String value);

  /// A copy with one audio channel, in the source choice dialog.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get sourceChoiceMono;

  /// A copy with two audio channels, in the source choice dialog.
  ///
  /// In en, this message translates to:
  /// **'Stereo'**
  String get sourceChoiceStereo;

  /// A copy with more than two audio channels, in the source choice dialog.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String sourceChoiceChannels(int count);

  /// Checkbox of the source choice dialog: take the rest of the items of this action from the chosen source too, when they have it.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use this source for the 1 remaining item} other{Use this source for the {count} remaining items}}'**
  String sourceChoiceRemember(int count);

  /// Name of the source in the Media Library's Videos section that lists the videos of all sources.
  ///
  /// In en, this message translates to:
  /// **'All videos'**
  String get mlSourceAllVideos;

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

  /// Message shown on desktop when the local library has no tracks yet.
  ///
  /// In en, this message translates to:
  /// **'The library is empty. Click Add media... to add folders.'**
  String get mlEmpty;

  /// Message in the Media Library's track pane when a source other than the desktop's local library has no tracks.
  ///
  /// In en, this message translates to:
  /// **'There\'s nothing in this source yet.'**
  String get mlSourceEmpty;

  /// Status shown while the library scans folders. {dots} is an animated trailing dot string, {count} the files found so far.
  ///
  /// In en, this message translates to:
  /// **'Scanning{dots} {count} files'**
  String mlScanning(int count, String dots);

  /// Status showing how many tracks the library list shows. {count} is the number of tracks.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String mlTrackCount(int count);

  /// Media Library context menu entry that replaces the playlist with the selected tracks and plays them. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Play item} other{Play items}}'**
  String mlMenuPlay(int count);

  /// Media Library context menu entry that appends the selected tracks to the playlist. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Enqueue item} other{Enqueue items}}'**
  String mlMenuEnqueue(int count);

  /// Media Library context menu entry that removes the selected tracks from the library without deleting files. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Remove item from Library} other{Remove items from Library}}'**
  String mlMenuRemove(int count);

  /// Media Library context menu entry that marks the selected podcast episodes as played.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark episode as played} other{Mark episodes as played}}'**
  String mlMenuMarkPlayed(int count);

  /// Media Library context menu entry that marks the selected podcast episodes as not played.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark episode as unplayed} other{Mark episodes as unplayed}}'**
  String mlMenuMarkUnplayed(int count);

  /// Media Library context menu entry that marks the selected audiobooks as finished.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark book as finished} other{Mark books as finished}}'**
  String mlMenuMarkBookPlayed(int count);

  /// Media Library context menu entry that marks the selected audiobooks as not started.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark book as not started} other{Mark books as not started}}'**
  String mlMenuMarkBookUnplayed(int count);

  /// Media Library context menu entry that loads an audiobook server's books again.
  ///
  /// In en, this message translates to:
  /// **'Refresh audiobooks'**
  String get mlMenuRefreshBooks;

  /// Media Library context menu entry that loads a podcast's episodes from its server again.
  ///
  /// In en, this message translates to:
  /// **'Refresh podcast'**
  String get mlMenuRefreshPodcast;

  /// Media Library context menu entry that bookmarks the selected tracks. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Bookmark item} other{Bookmark items}}'**
  String mlMenuBookmark(int count);

  /// Media Library context menu entry that opens the rating submenu for the selected tracks. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Rate item} other{Rate items}}'**
  String mlMenuRate(int count);

  /// Media Library context menu entry that shows the selected tracks in the system file manager. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Explore item folder} other{Explore items folders}}'**
  String mlMenuExplore(int count);

  /// Media Library context menu submenu whose entries enqueue a playlist built from the selected tracks.
  ///
  /// In en, this message translates to:
  /// **'Generate playlist'**
  String get mlMenuGenerate;

  /// Entry of the Generate playlist submenu: tracks by the artists of the selected tracks.
  ///
  /// In en, this message translates to:
  /// **'More by the same artists'**
  String get mlGenerateSameArtist;

  /// Entry of the Generate playlist submenu: tracks of the albums of the selected tracks.
  ///
  /// In en, this message translates to:
  /// **'From the same albums'**
  String get mlGenerateSameAlbum;

  /// Entry of the Generate playlist submenu: tracks in the genres of the selected tracks.
  ///
  /// In en, this message translates to:
  /// **'In the same genres'**
  String get mlGenerateSameGenre;

  /// Entry of the Generate playlist submenu: tracks that share an artist, a genre or an album with the selected tracks, the closest first.
  ///
  /// In en, this message translates to:
  /// **'Similar (artist, genre or album)'**
  String get mlGenerateSimilar;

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

  /// Part of the Media Library status line: how many tracks are selected, or listed when only an artist or album is selected, e.g. "1 artist, 3 albums, 16 tracks". {count} is the number of tracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String mlSelectedTrackCount(int count);

  /// Media Library menu entry that removes every track from the library.
  ///
  /// In en, this message translates to:
  /// **'Clear Library'**
  String get mlClearLibrary;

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

  /// Menu entry that opens the Media Library preferences. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Media Library Preferences...'**
  String get mlPreferences;

  /// Menu entry that starts or stops the selected visualization plug-in.
  ///
  /// In en, this message translates to:
  /// **'Start/Stop plug-in'**
  String get startStopPlugin;

  /// Menu entry that chooses the visualization plug-in. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Visualizers...'**
  String get selectPlugin;

  /// Name of the Main Window in the Windows menu.
  ///
  /// In en, this message translates to:
  /// **'Main Window'**
  String get mainWindow;

  /// Name of the Media Library window in the Windows menu.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get mediaLibrary;

  /// Generic name for a window a modern skin defines of its own.
  ///
  /// In en, this message translates to:
  /// **'Skin Window'**
  String get skinWindow;

  /// Explains the list of the skin's own windows in Skin Settings.
  ///
  /// In en, this message translates to:
  /// **'Panels this skin brings of its own, such as its color and opacity settings.'**
  String get skinWindowsHint;

  /// Shown instead of the skin's windows while another skin is on.
  ///
  /// In en, this message translates to:
  /// **'Put this skin on to open the panels it brings of its own.'**
  String get skinWindowsHintInactive;

  /// Tab of Skin Settings that lists the skin's own windows.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get modernSettingsWindows;

  /// Heading of the switches a skin's own windows carry, listed in Skin Settings.
  ///
  /// In en, this message translates to:
  /// **'Skin options'**
  String get modernSettingsSkinOptions;

  /// Name of the Thinger window, the classic player combined browser, in the Windows menu.
  ///
  /// In en, this message translates to:
  /// **'Thinger'**
  String get thinger;

  /// Native window title of the Equalizer window.
  ///
  /// In en, this message translates to:
  /// **'Amped Equalizer'**
  String get ampedEqualizerWindow;

  /// Native window title of the Playlist Editor window.
  ///
  /// In en, this message translates to:
  /// **'Amped Playlist Editor'**
  String get ampedPlaylistWindow;

  /// Native window title of the Video window.
  ///
  /// In en, this message translates to:
  /// **'Amped Video'**
  String get ampedVideoWindow;

  /// Native window title of the Media Library window.
  ///
  /// In en, this message translates to:
  /// **'Amped Library'**
  String get ampedLibraryWindow;

  /// Native window title of the Thinger window.
  ///
  /// In en, this message translates to:
  /// **'Amped Thinger'**
  String get ampedThingerWindow;

  /// Native window title of the Visualization window.
  ///
  /// In en, this message translates to:
  /// **'Amped Visualization'**
  String get ampedVisualizationWindow;

  /// Native window title of the Album Art window.
  ///
  /// In en, this message translates to:
  /// **'Amped Album Art'**
  String get ampedAlbumArtWindow;

  /// Name of the Album Art window in menus.
  ///
  /// In en, this message translates to:
  /// **'Album Art'**
  String get albumArt;

  /// Album Art menu entry that reloads the artwork for the current track.
  ///
  /// In en, this message translates to:
  /// **'Refresh album art'**
  String get refreshAlbumArt;

  /// Album Art menu entry that downloads artwork for the current track.
  ///
  /// In en, this message translates to:
  /// **'Get album art'**
  String get getAlbumArt;

  /// Album Art menu entry that opens the folder holding the artwork in the file manager.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openAlbumArtFolder;

  /// Album Art option that keeps the window square-proportioned while it is resized.
  ///
  /// In en, this message translates to:
  /// **'Lock aspect ratio'**
  String get lockAspectRatio;

  /// Title of the equalizer presets dialog.
  ///
  /// In en, this message translates to:
  /// **'Amped EQ Presets'**
  String get ampedPresetsTitle;

  /// Title of the equalizer auto-load presets dialog.
  ///
  /// In en, this message translates to:
  /// **'Amped EQ Auto-load Presets'**
  String get ampedAutoLoadPresetsTitle;

  /// Title of the Preferences window.
  ///
  /// In en, this message translates to:
  /// **'Amped Preferences'**
  String get ampedPreferencesTitle;

  /// Title of the window that announces a new release of Amped.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateTitle;

  /// Heading of the update window.
  ///
  /// In en, this message translates to:
  /// **'Amped {version} is available.'**
  String updateAvailable(String version);

  /// Button of the update window that dismisses it.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get updateIgnore;

  /// Button of the update window that opens the page to download the new release from.
  ///
  /// In en, this message translates to:
  /// **'Go to downloads'**
  String get updateDownload;

  /// The Preferences page about new releases of Amped.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updatePreferences;

  /// Heading above the update-check options on the Updates preferences page.
  ///
  /// In en, this message translates to:
  /// **'Update checks'**
  String get updateChecksSection;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Update automatically'**
  String get updateModeAutomatic;

  /// Explains the automatic update choice.
  ///
  /// In en, this message translates to:
  /// **'Download each new version to your Downloads folder and open it.'**
  String get updateModeAutomaticHint;

  /// Shown instead when Amped can't tell how it was installed.
  ///
  /// In en, this message translates to:
  /// **'Amped can\'t update this copy of itself.'**
  String get updateModeAutomaticUnavailable;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Only notify me'**
  String get updateModeNotify;

  /// Explains the notify choice.
  ///
  /// In en, this message translates to:
  /// **'Say when a new version is available.'**
  String get updateModeNotifyHint;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Don\'t check for updates'**
  String get updateModeOff;

  /// Explains the choice not to check.
  ///
  /// In en, this message translates to:
  /// **'Amped never looks for new versions.'**
  String get updateModeOffHint;

  /// Above the button that opens Amped's website.
  ///
  /// In en, this message translates to:
  /// **'You can also download and install any new version yourself.'**
  String get updateManualHint;

  /// Button that opens Amped's website to download it by hand.
  ///
  /// In en, this message translates to:
  /// **'Get it from the website'**
  String get updateWebsite;

  /// Button of the update window.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updateInstall;

  /// Progress of the update's download.
  ///
  /// In en, this message translates to:
  /// **'Downloading... {percent}%'**
  String updateDownloading(int percent);

  /// Shown when the update couldn't be downloaded.
  ///
  /// In en, this message translates to:
  /// **'The download failed. Try again, or get it from the website.'**
  String get updateFailed;

  /// Button that retries the update's download.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get updateRetry;

  /// Button that opens the downloaded update.
  ///
  /// In en, this message translates to:
  /// **'Open installer'**
  String get updateOpenInstaller;

  /// Button that opens the folder the downloaded update is in.
  ///
  /// In en, this message translates to:
  /// **'Show in Downloads'**
  String get updateShowFile;

  /// Shown when the update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Open it to install the update.'**
  String updateReady(String file);

  /// Shown on macOS when the update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Quit Amped, then drag the new version into Applications.'**
  String updateReadyMac(String file);

  /// Shown when an AppImage update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Quit Amped, then run it in place of your old AppImage.'**
  String updateReadyAppImage(String file);

  /// Title of the About dialog.
  ///
  /// In en, this message translates to:
  /// **'About Amped'**
  String get aboutAmpedTitle;

  /// Preferences page that chooses which file types open with Amped.
  ///
  /// In en, this message translates to:
  /// **'File Types'**
  String get fileTypes;

  /// Preferences page and generic name for the playlist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlist;

  /// Preferences page for how track titles are formatted.
  ///
  /// In en, this message translates to:
  /// **'Titles'**
  String get titles;

  /// Tab of the skins preferences that lists installed skins.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get skinsInstalled;

  /// Tab of the skins preferences that shows the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Browser'**
  String get skinsOnline;

  /// Tab of the skins preferences for the active modern skin's options and color themes.
  ///
  /// In en, this message translates to:
  /// **'Skin Settings'**
  String get modernSettings;

  /// Preferences section that lists plug-ins.
  ///
  /// In en, this message translates to:
  /// **'Plug-ins'**
  String get plugins;

  /// Plug-in category: input plug-ins that decode audio formats.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get input;

  /// Plug-in category: output plug-ins that play audio.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get output;

  /// Label that marks a skin as a modern (Wasabi 3 and 5, Wasabi) skin.
  ///
  /// In en, this message translates to:
  /// **'Modern skin'**
  String get modernSkin;

  /// Label that marks a skin as an original bitmap skin.
  ///
  /// In en, this message translates to:
  /// **'Classic skin'**
  String get classicSkin;

  /// Label that marks a skin as one made for Bamp and converted to classic bitmaps.
  ///
  /// In en, this message translates to:
  /// **'Bamp skin'**
  String get bampSkin;

  /// Label that marks a skin as one made for Audacious and converted to classic bitmaps.
  ///
  /// In en, this message translates to:
  /// **'Audacious skin'**
  String get audaciousSkin;

  /// Instructions for installing a skin archive.
  ///
  /// In en, this message translates to:
  /// **'You can also open a .wsz or .wal file with Amped, or drop it on the dock icon or any Amped window.'**
  String get skinInstallHint;

  /// Heading and Preferences page of the visualizer presets.
  ///
  /// In en, this message translates to:
  /// **'Visualizers'**
  String get visualizers;

  /// Heading over the visualizers that come with the app.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get visBuiltInHeading;

  /// Heading over the visualizers the user imported or copied.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get visCustomHeading;

  /// What a screen reader says for the check mark by the visualizer in use.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get visActive;

  /// Who made a visualizer.
  ///
  /// In en, this message translates to:
  /// **'By {author}'**
  String visPresetAuthor(String author);

  /// Button that makes an editable copy of a built-in visualizer.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyVisPreset;

  /// The name a copy of a visualizer is given.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String visPresetCopyName(String name);

  /// Tooltip of the button, by a visualizer in the list, that opens it in the studio window.
  ///
  /// In en, this message translates to:
  /// **'Edit in the studio'**
  String get editVisPreset;

  /// Button that opens the visualizer studio window.
  ///
  /// In en, this message translates to:
  /// **'Launch Visualization Studio'**
  String get launchVisStudio;

  /// Button that puts a visualizer's settings back to its own defaults.
  ///
  /// In en, this message translates to:
  /// **'Reset settings'**
  String get visResetSettings;

  /// Title of the window that edits a visualizer.
  ///
  /// In en, this message translates to:
  /// **'Visualizer Studio'**
  String get visStudioTitle;

  /// Button that chooses visualizer preset files to add. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Import preset...'**
  String get importVisPreset;

  /// Button that saves a copy of the selected visualizer preset. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Export...'**
  String get exportVisPreset;

  /// Button that deletes a visualizer preset the user added, after asking.
  ///
  /// In en, this message translates to:
  /// **'Remove...'**
  String get removeVisPreset;

  /// Asks before deleting a visualizer preset.
  ///
  /// In en, this message translates to:
  /// **'Remove the preset \"{name}\"? Its file is deleted.'**
  String removeVisPresetQuestion(String name);

  /// Title of the dialog that chooses visualizer preset files.
  ///
  /// In en, this message translates to:
  /// **'Import visualizer presets'**
  String get importVisPresetTitle;

  /// Title of the dialog that saves a visualizer preset.
  ///
  /// In en, this message translates to:
  /// **'Export visualizer preset'**
  String get exportVisPresetTitle;

  /// Name of the visualizer preset file type in file dialogs.
  ///
  /// In en, this message translates to:
  /// **'Visualizer presets (*.ampvis;*.avz;*.aviz)'**
  String get visPresetFiles;

  /// Button that starts the selected plug-in.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// Tagline shown under the app name in the About dialog.
  ///
  /// In en, this message translates to:
  /// **'Crank it up.'**
  String get ampedTagline;

  /// Button in the About dialog that opens a new issue on the issue tracker, with the log filled in.
  ///
  /// In en, this message translates to:
  /// **'Report a bug'**
  String get aboutReportBug;

  /// Shown in the About dialog after Report a bug, where the log went.
  ///
  /// In en, this message translates to:
  /// **'The issue page is open, with the latest log lines filled in. The whole log is on your clipboard: paste it into the report if it was cut short. Nothing is sent until you submit it there.'**
  String get aboutReportBugNote;

  /// Shown in the About dialog when the browser did not open for Report a bug.
  ///
  /// In en, this message translates to:
  /// **'The issue page could not be opened. The log is on your clipboard.'**
  String get aboutReportBugFailed;

  /// macOS application menu entry that opens the About dialog.
  ///
  /// In en, this message translates to:
  /// **'About Amped'**
  String get macAboutMenu;

  /// macOS application menu entry that hides the app.
  ///
  /// In en, this message translates to:
  /// **'Hide Amped'**
  String get macHideMenu;

  /// macOS application menu entry that quits the app.
  ///
  /// In en, this message translates to:
  /// **'Quit Amped'**
  String get macQuitMenu;

  /// Confirmation button of an open dialog.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openAction;

  /// Button that closes a window or dialog.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Message shown when there are no equalizer presets.
  ///
  /// In en, this message translates to:
  /// **'No presets'**
  String get noPresets;

  /// Label of the field for naming an equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get presetName;

  /// Name of the built-in equalizer preset that has no adjustment.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultPreset;

  /// Validation message shown when saving a preset without a name.
  ///
  /// In en, this message translates to:
  /// **'Enter a preset name.'**
  String get enterPresetName;

  /// Message shown when a plug-in has no configuration dialog.
  ///
  /// In en, this message translates to:
  /// **'This plug-in has no configuration.'**
  String get pluginNoConfiguration;

  /// Check box in a visualization's options, and item in the phone visualizer's menu, that shows the playing song's title over the picture.
  ///
  /// In en, this message translates to:
  /// **'Show song title'**
  String get visShowSongTitle;

  /// Confirmation button of a dialog.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Button that restores settings to their default values.
  ///
  /// In en, this message translates to:
  /// **'Defaults'**
  String get defaults;

  /// Label of a color setting.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// Label of the red channel of a color.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get red;

  /// Label of the green channel of a color.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get green;

  /// Label of the blue channel of a color.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get blue;

  /// Name of the built-in "Classical" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Classical'**
  String get eqPresetClassical;

  /// Name of the built-in "Club" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Club'**
  String get eqPresetClub;

  /// Name of the built-in "Dance" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Dance'**
  String get eqPresetDance;

  /// Name of the built-in "Flat" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get eqPresetFlat;

  /// Name of the built-in "Laptop speakers/headphones" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Laptop speakers/headphones'**
  String get eqPresetLaptop;

  /// Name of the built-in "Large hall" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Large hall'**
  String get eqPresetLargeHall;

  /// Name of the built-in "Party" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Party'**
  String get eqPresetParty;

  /// Name of the built-in "Pop" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Pop'**
  String get eqPresetPop;

  /// Name of the built-in "Reggae" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Reggae'**
  String get eqPresetReggae;

  /// Name of the built-in "Rock" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Rock'**
  String get eqPresetRock;

  /// Name of the built-in "Soft" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get eqPresetSoft;

  /// Name of the built-in "Ska" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Ska'**
  String get eqPresetSka;

  /// Name of the built-in "Full Bass" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Full Bass'**
  String get eqPresetFullBass;

  /// Name of the built-in "Soft Rock" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Soft Rock'**
  String get eqPresetSoftRock;

  /// Name of the built-in "Full Treble" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Full Treble'**
  String get eqPresetFullTreble;

  /// Name of the built-in "Full Bass & Treble" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Full Bass & Treble'**
  String get eqPresetFullBassTreble;

  /// Name of the built-in "Live" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get eqPresetLive;

  /// Name of the built-in "Techno" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Techno'**
  String get eqPresetTechno;

  /// Name of the built-in "Hall" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Hall'**
  String get eqPresetHall;

  /// Name of the built-in "Room" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get eqPresetRoom;

  /// Name of the built-in "Arena" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Arena'**
  String get eqPresetArena;

  /// Name of the built-in "Studio" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get eqPresetStudio;

  /// Name of the built-in "Stadium" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Stadium'**
  String get eqPresetStadium;

  /// Name of the built-in "Space" equalizer preset, as in the classic player's preset list.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get eqPresetSpace;

  /// Name of the built-in "Spoken Word" equalizer preset, tuned for audiobooks and podcasts.
  ///
  /// In en, this message translates to:
  /// **'Spoken Word'**
  String get eqPresetSpokenWord;

  /// Title of the dialog for choosing skin files to install.
  ///
  /// In en, this message translates to:
  /// **'Add Skins'**
  String get addSkinsTitle;

  /// File type filter in file dialogs for audio files.
  ///
  /// In en, this message translates to:
  /// **'Audio files'**
  String get audioFiles;

  /// File type filter in file dialogs for video files.
  ///
  /// In en, this message translates to:
  /// **'Video files'**
  String get videoFiles;

  /// Video preference: open the video window automatically when a video starts playing.
  ///
  /// In en, this message translates to:
  /// **'Show the video window when a video starts'**
  String get videoAutoOpen;

  /// Video preference: close the video window automatically when the video stops.
  ///
  /// In en, this message translates to:
  /// **'Hide the video window when the video stops'**
  String get videoAutoClose;

  /// Video preference: stop playback when the video window is closed.
  ///
  /// In en, this message translates to:
  /// **'Stop playback when the video window is closed'**
  String get videoStopOnClose;

  /// Hint under the stop-on-close video preference explaining the Shift shortcut.
  ///
  /// In en, this message translates to:
  /// **'Hold Shift while closing the window to keep playing.'**
  String get videoStopOnCloseHint;

  /// Video preference: continue a video where it was left off without asking.
  ///
  /// In en, this message translates to:
  /// **'Resume videos automatically'**
  String get videoAutoResume;

  /// Heading of the group of video window options on the Video preferences page.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get window;

  /// File type filter in file dialogs for playlist files.
  ///
  /// In en, this message translates to:
  /// **'Playlist files'**
  String get playlistFiles;

  /// File type filter in file dialogs that matches every file. The pattern in parentheses is literal.
  ///
  /// In en, this message translates to:
  /// **'All files (*.*)'**
  String get allFiles;

  /// File type filter in file dialogs that matches every format Amped can play.
  ///
  /// In en, this message translates to:
  /// **'All supported types'**
  String get allSupportedTypes;

  /// File type filter in file dialogs for skin archives. The patterns in parentheses are literal.
  ///
  /// In en, this message translates to:
  /// **'skins (*.wsz;*.wal)'**
  String get skinFiles;

  /// Title of the dialog for choosing files to open.
  ///
  /// In en, this message translates to:
  /// **'Open file(s)'**
  String get openFilesTitle;

  /// Title of the dialog for choosing a folder to open.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolderTitle;

  /// Title of the dialog for entering a URL to open.
  ///
  /// In en, this message translates to:
  /// **'Open URL'**
  String get openUrlTitle;

  /// Title of the dialog for choosing files to add to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add file(s) to playlist'**
  String get addFilesToPlaylistTitle;

  /// Title of the dialog for choosing a folder to add to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add folder to playlist'**
  String get addFolderToPlaylistTitle;

  /// Title of the dialog for entering a URL to add to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add URL to playlist'**
  String get addUrlToPlaylistTitle;

  /// Title of the dialog for choosing a playlist file to load.
  ///
  /// In en, this message translates to:
  /// **'Load playlist'**
  String get loadPlaylistTitle;

  /// Save dialog file type for M3U playlists. The pattern in parentheses is literal.
  ///
  /// In en, this message translates to:
  /// **'M3U Playlist (*.m3u)'**
  String get m3uPlaylistType;

  /// Save dialog file type for PLS playlists. The pattern in parentheses is literal.
  ///
  /// In en, this message translates to:
  /// **'PLS Playlist (*.pls)'**
  String get plsPlaylistType;

  /// Save dialog file type for M3U8 (UTF-8 M3U) playlists. The pattern in parentheses is literal.
  ///
  /// In en, this message translates to:
  /// **'M3U8 Playlist (*.m3u8)'**
  String get m3u8PlaylistType;

  /// Title of the dialog for saving the playlist to a file.
  ///
  /// In en, this message translates to:
  /// **'Save playlist'**
  String get savePlaylistTitle;

  /// File type filter in file dialogs for equalizer preset files. The pattern in parentheses is literal.
  ///
  /// In en, this message translates to:
  /// **'EQ files (*.eqf)'**
  String get eqFiles;

  /// Title of the dialog for choosing an equalizer preset file to load.
  ///
  /// In en, this message translates to:
  /// **'Load EQ file'**
  String get loadEqFileTitle;

  /// Title of the dialog for saving equalizer presets to a file.
  ///
  /// In en, this message translates to:
  /// **'Save EQ file'**
  String get saveEqFileTitle;

  /// Label of the file type selector in save dialogs.
  ///
  /// In en, this message translates to:
  /// **'Save as type:'**
  String get saveAsTypeLabel;

  /// Prompt above the URL field in the open URL dialog.
  ///
  /// In en, this message translates to:
  /// **'Enter the URL of a file to play:'**
  String get enterUrlPrompt;

  /// Title of the Jump to file dialog, which finds a track in the playlist by typing.
  ///
  /// In en, this message translates to:
  /// **'Jump to file'**
  String get jumpToFileTitle;

  /// Placeholder in the search field of the Jump to file dialog.
  ///
  /// In en, this message translates to:
  /// **'Search the playlist'**
  String get jumpToFileHint;

  /// Message shown in Jump to file when nothing matches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get jumpToFileNoMatches;

  /// Title of the file info dialog.
  ///
  /// In en, this message translates to:
  /// **'File Info'**
  String get fileInfoTitle;

  /// Tab of the file info dialog with the common tags.
  ///
  /// In en, this message translates to:
  /// **'Basic Info'**
  String get basicInfo;

  /// Tab of the file info dialog with raw tag details.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advancedTab;

  /// Group heading in the file info dialog for tags.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get metadataGroup;

  /// Group heading in the file info dialog for technical format details.
  ///
  /// In en, this message translates to:
  /// **'Format Info'**
  String get formatInfoGroup;

  /// Group heading in the file info dialog for ReplayGain loudness values.
  ///
  /// In en, this message translates to:
  /// **'Replay Gain'**
  String get replayGainGroup;

  /// Label of the track number field. The number sign stands for 'number'.
  ///
  /// In en, this message translates to:
  /// **'Track #'**
  String get tagTrack;

  /// Label of the disc number field. The number sign stands for 'number'.
  ///
  /// In en, this message translates to:
  /// **'Disc #'**
  String get tagDisc;

  /// Label of the beats-per-minute field.
  ///
  /// In en, this message translates to:
  /// **'BPM'**
  String get tagBpm;

  /// Label of the track title field.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get tagTitle;

  /// Label of the artist field.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get tagArtist;

  /// Label of the album field.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get tagAlbum;

  /// Label of the album artist field.
  ///
  /// In en, this message translates to:
  /// **'Album Artist'**
  String get tagAlbumArtist;

  /// Label of the release year field.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get tagYear;

  /// Label of the genre field.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get tagGenre;

  /// Label of the comment field.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get tagComment;

  /// Label of the composer field.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get tagComposer;

  /// Label of the publisher field.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get tagPublisher;

  /// Label of the field holding the file's AcoustID audio fingerprint.
  ///
  /// In en, this message translates to:
  /// **'AcoustID Fingerprint'**
  String get tagAcoustIdFingerprint;

  /// Tooltip of the button that opens the list of standard genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genreListTooltip;

  /// Name of the MP3 container shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'MPEG audio'**
  String get formatMp3;

  /// Name of the FLAC format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'FLAC'**
  String get formatFlac;

  /// Name of the Ogg Vorbis format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Vorbis'**
  String get formatOggVorbis;

  /// Name of the Ogg Opus format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Opus'**
  String get formatOggOpus;

  /// Name of the Ogg Speex format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Speex'**
  String get formatOggSpeex;

  /// Name of the Ogg FLAC format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg FLAC'**
  String get formatOggFlac;

  /// Name shown in the file info format details for Monkey's Audio, Musepack, WavPack, TTA and TAK files, whose tags are APEv2.
  ///
  /// In en, this message translates to:
  /// **'APE-tagged audio'**
  String get formatApeTagged;

  /// Name of the WAV format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'WAV'**
  String get formatWav;

  /// Shown in the file info format details when the file's format is not recognized.
  ///
  /// In en, this message translates to:
  /// **'Unknown format'**
  String get formatUnknown;

  /// Format details line listing the tag formats in the file. {tags} is a comma-separated list such as ID3v2.
  ///
  /// In en, this message translates to:
  /// **'Tags: {tags}'**
  String formatInfoTags(String tags);

  /// Format details line shown when the file has no tags.
  ///
  /// In en, this message translates to:
  /// **'Tags: none'**
  String get formatInfoNoTags;

  /// Format details line with the file size. {bytes} is the size in bytes.
  ///
  /// In en, this message translates to:
  /// **'Size: {bytes} bytes'**
  String formatInfoSize(int bytes);

  /// Label of a stream's address in the File Info box of phones and tablets.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get fileInfoAddress;

  /// Format details line with the track length. {seconds} is the length in seconds.
  ///
  /// In en, this message translates to:
  /// **'Length: {seconds} seconds'**
  String formatInfoLength(int seconds);

  /// Format details line with the bitrate. {kbps} is kilobits per second.
  ///
  /// In en, this message translates to:
  /// **'Bitrate: {kbps} kbps'**
  String formatInfoBitrate(int kbps);

  /// Format details line with the sample rate. {hz} is hertz.
  ///
  /// In en, this message translates to:
  /// **'Sample rate: {hz} Hz'**
  String formatInfoSampleRate(int hz);

  /// Format details value for a one-channel file.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get channelsMono;

  /// Format details value for a two-channel file.
  ///
  /// In en, this message translates to:
  /// **'Stereo'**
  String get channelsStereo;

  /// Format details value for a file with another number of channels. {count} is the channel count.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String channelsCount(int count);

  /// Format details line with the track's ReplayGain value. {gain} is the formatted gain, such as -6.2 dB.
  ///
  /// In en, this message translates to:
  /// **'Track gain: {gain}'**
  String replayGainTrack(String gain);

  /// Format details line with the album's ReplayGain value. {gain} is the formatted gain, such as -6.2 dB.
  ///
  /// In en, this message translates to:
  /// **'Album gain: {gain}'**
  String replayGainAlbum(String gain);

  /// Error shown when a file's tags can't be read. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read this file\'s tags: {error}'**
  String fileInfoReadError(String error);

  /// Error shown when tags can't be saved to a file. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the tags: {error}'**
  String fileInfoWriteError(String error);

  /// Message shown in the advanced tab when the file has no tags to list.
  ///
  /// In en, this message translates to:
  /// **'This file has no tags.'**
  String get fileInfoNoRawTags;

  /// Tab of the file info dialog for cover art.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get artworkTab;

  /// Tab of the file info dialog for the ID3v1 tag. ID3v1 is a format name.
  ///
  /// In en, this message translates to:
  /// **'ID3v1'**
  String get id3v1Tab;

  /// Tab of the file info dialog for the ID3v2 tag. ID3v2 is a format name.
  ///
  /// In en, this message translates to:
  /// **'ID3v2'**
  String get id3v2Tab;

  /// Checkbox that writes an ID3v1 tag into the file when saving.
  ///
  /// In en, this message translates to:
  /// **'Include ID3v1 tag in file'**
  String get includeId3v1;

  /// Checkbox that writes an ID3v2 tag into the file when saving.
  ///
  /// In en, this message translates to:
  /// **'Include ID3v2 tag in file'**
  String get includeId3v2;

  /// Button that copies the current fields into the ID3v1 tag.
  ///
  /// In en, this message translates to:
  /// **'Copy to ID3v1'**
  String get copyToId3v1;

  /// Button that copies the current fields into the ID3v2 tag.
  ///
  /// In en, this message translates to:
  /// **'Copy to ID3v2'**
  String get copyToId3v2;

  /// Group heading of the artwork editor in the file info dialog.
  ///
  /// In en, this message translates to:
  /// **'Artwork editor'**
  String get artworkEditorGroup;

  /// Label of the selector that chooses what kind of picture an artwork is.
  ///
  /// In en, this message translates to:
  /// **'Artwork type:'**
  String get artworkTypeLabel;

  /// Button that opens a chooser to pick an image. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Choose...'**
  String get uploadArtwork;

  /// Button that downloads artwork for the file.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadArtwork;

  /// Notice shown when the file format can't hold artwork, so the cover is stored in Amped's own database instead.
  ///
  /// In en, this message translates to:
  /// **'This file can\'t hold artwork, so the cover was kept in Amped\'s database.'**
  String get artworkStoredInDatabase;

  /// Message shown when an artwork search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No artwork found. Check the Artist and Album fields.'**
  String get artworkNotFound;

  /// Button that replaces the current artwork. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Change...'**
  String get changeArtwork;

  /// Button that saves the artwork to an image file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Save As...'**
  String get saveArtworkAs;

  /// Button that removes the artwork.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteArtwork;

  /// Placeholder shown where artwork would be when there is none.
  ///
  /// In en, this message translates to:
  /// **'(no image)'**
  String get noImage;

  /// Details line under an artwork. {type} is the artwork type, {width} and {height} are pixel sizes, {origin} says where it is stored and {format} is the image format.
  ///
  /// In en, this message translates to:
  /// **'{type}: {width}x{height}, origin: {origin}, type: {format}'**
  String artworkDetails(
    String type,
    String width,
    String height,
    String origin,
    String format,
  );

  /// Artwork origin value meaning the picture is embedded in the file.
  ///
  /// In en, this message translates to:
  /// **'embedded'**
  String get artworkOriginEmbedded;

  /// Shown in artwork details when the image format is unknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get unknownMime;

  /// File type filter in file dialogs for image files.
  ///
  /// In en, this message translates to:
  /// **'Image Files'**
  String get imageFiles;

  /// Title of the dialog for choosing an artwork image.
  ///
  /// In en, this message translates to:
  /// **'Load Artwork'**
  String get loadArtworkTitle;

  /// Title of the dialog for saving artwork to an image file.
  ///
  /// In en, this message translates to:
  /// **'Save Artwork'**
  String get saveArtworkTitle;

  /// File type filter in file dialogs for JPEG images.
  ///
  /// In en, this message translates to:
  /// **'JPEG Files'**
  String get jpegFiles;

  /// File type filter in file dialogs for PNG images.
  ///
  /// In en, this message translates to:
  /// **'PNG Files'**
  String get pngFiles;

  /// File type filter in file dialogs for GIF images.
  ///
  /// In en, this message translates to:
  /// **'GIF Files'**
  String get gifFiles;

  /// File type filter in file dialogs for BMP images.
  ///
  /// In en, this message translates to:
  /// **'BMP Files'**
  String get bmpFiles;

  /// File type filter in file dialogs for WebP images.
  ///
  /// In en, this message translates to:
  /// **'WebP Files'**
  String get webpFiles;

  /// Error shown when the chosen file isn't an image Amped can embed.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t an image amped can embed.'**
  String get artworkNotAnImage;

  /// Error shown when the file's format can't store pictures.
  ///
  /// In en, this message translates to:
  /// **'Pictures can\'t be stored in this file.'**
  String get artworkNotEditable;

  /// Error shown when a file's pictures can't be read. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the pictures: {error}'**
  String fileInfoPicturesReadError(String error);

  /// Artwork type choice: other. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get artworkTypeOther;

  /// Artwork type choice: file icon, a 32x32 PNG. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'File icon (32x32 PNG)'**
  String get artworkTypeFileIcon;

  /// Artwork type choice: other file icon. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Other file icon'**
  String get artworkTypeOtherFileIcon;

  /// Artwork type choice: front cover. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Front cover'**
  String get artworkTypeFrontCover;

  /// Artwork type choice: back cover. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Back cover'**
  String get artworkTypeBackCover;

  /// Artwork type choice: leaflet page. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Leaflet page'**
  String get artworkTypeLeaflet;

  /// Artwork type choice: media label side. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Media (label side)'**
  String get artworkTypeMedia;

  /// Artwork type choice: lead artist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Lead artist'**
  String get artworkTypeLeadArtist;

  /// Artwork type choice: artist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get artworkTypeArtist;

  /// Artwork type choice: conductor. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Conductor'**
  String get artworkTypeConductor;

  /// Artwork type choice: band. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get artworkTypeBand;

  /// Artwork type choice: composer. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get artworkTypeComposer;

  /// Artwork type choice: lyricist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Lyricist'**
  String get artworkTypeLyricist;

  /// Artwork type choice: recording location. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Recording location'**
  String get artworkTypeRecordingLocation;

  /// Artwork type choice: taken during recording. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'During recording'**
  String get artworkTypeDuringRecording;

  /// Artwork type choice: taken during performance. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'During performance'**
  String get artworkTypeDuringPerformance;

  /// Artwork type choice: video screen capture. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Video screen capture'**
  String get artworkTypeVideoCapture;

  /// Artwork type choice: a bright colored fish (an ID3 standard picture type). Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'A bright colored fish'**
  String get artworkTypeBrightFish;

  /// Artwork type choice: illustration. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Illustration'**
  String get artworkTypeIllustration;

  /// Artwork type choice: band logo. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Band logo'**
  String get artworkTypeBandLogo;

  /// Artwork type choice: publisher logo. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Publisher logo'**
  String get artworkTypePublisherLogo;

  /// Tooltip on a field that the file's format can't store.
  ///
  /// In en, this message translates to:
  /// **'This field can\'t be stored in this file type.'**
  String get fileInfoNotEditable;

  /// Column heading for the tag name in the advanced tag list.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get tagNameColumn;

  /// Column heading for the tag value in the advanced tag list.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get tagValueColumn;

  /// Title of the dialog that edits tags of the selected files.
  ///
  /// In en, this message translates to:
  /// **'Edit Item Metadata'**
  String get editMetadataTitle;

  /// Count of items selected in the metadata editor. {count} is the number of items; singular and plural forms are provided.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item selected} other{{count} items selected}}'**
  String itemsSelected(int count);

  /// Warning in the metadata editor about files that can't be read. {count} is the number of files.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file can\'t be read and will be left alone.} other{{count} files can\'t be read and will be left alone.}}'**
  String filesUnreadableSkipped(int count);

  /// Progress text while tags are saved to files. {done} of {total} files are done.
  ///
  /// In en, this message translates to:
  /// **'Updating {done} of {total}...'**
  String updatingFiles(int done, int total);

  /// Button that saves the edited fields to the selected files.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateAction;

  /// Notice that the selected files can't store a field.
  ///
  /// In en, this message translates to:
  /// **'These files can\'t store this field'**
  String get fieldNotStorable;

  /// Hint on a field whose value differs among the selected files. {count} is the number of distinct values.
  ///
  /// In en, this message translates to:
  /// **'{count} different values, kept unless ticked'**
  String fieldMultipleValues(int count);

  /// Hint on a field that is filled in only for some selected files. {filled} of {total} files have a value.
  ///
  /// In en, this message translates to:
  /// **'Set in {filled} of {total} files'**
  String fieldSetInSome(int filled, int total);

  /// Hint on a field that some selected files can't store. {count} is the number of files; singular and plural forms are provided.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Not saved to 1 file that can\'t store it} other{Not saved to {count} files that can\'t store it}}'**
  String fieldNotStorableIn(int count);

  /// Heading above the list of files that couldn't be updated. {count} is the number of files; singular and plural forms are provided.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file couldn\'t be updated:} other{{count} files couldn\'t be updated:}}'**
  String filesNotUpdated(int count);

  /// Preferences page and heading for notification settings.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// Hint under the master notifications switch.
  ///
  /// In en, this message translates to:
  /// **'Turn this off to disable all notifications, in-app and system.'**
  String get notificationsEnabledHint;

  /// Heading of the group of notification settings taken from the skin.
  ///
  /// In en, this message translates to:
  /// **'Skin Notifications'**
  String get skinNotifications;

  /// Notification option: show the notification whatever the window state.
  ///
  /// In en, this message translates to:
  /// **'Show always'**
  String get notificationShowAlways;

  /// Notification option: show the notification when the main window is shaded or minimized.
  ///
  /// In en, this message translates to:
  /// **'Show with windowshade / minimized'**
  String get notificationShowWindowshade;

  /// Notification option: show the notification only when the main window is minimized.
  ///
  /// In en, this message translates to:
  /// **'Show only when minimized'**
  String get notificationShowMinimized;

  /// Notification option: suppress notifications while a window is fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Disable in fullscreen'**
  String get notificationDisableFullscreen;

  /// Notification option: include the now-playing artwork in the notification.
  ///
  /// In en, this message translates to:
  /// **'Show now playing artwork'**
  String get notificationShowArtwork;

  /// Label of the setting for how long the notification takes to fade in.
  ///
  /// In en, this message translates to:
  /// **'Fade in time'**
  String get notificationFadeIn;

  /// Label of the setting for how long the notification stays fully visible.
  ///
  /// In en, this message translates to:
  /// **'Hold time'**
  String get notificationHold;

  /// Label of the setting for how long the notification takes to fade out.
  ///
  /// In en, this message translates to:
  /// **'Fade out time'**
  String get notificationFadeOut;

  /// Value label of a duration setting. {seconds} is the number of seconds, as text.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String notificationSeconds(String seconds);

  /// Heading of the group of notification settings for notifications drawn by Amped.
  ///
  /// In en, this message translates to:
  /// **'In-App Notifications'**
  String get inAppNotifications;

  /// Heading of the notification settings for newly added podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'New episodes'**
  String get newEpisodeNotifications;

  /// Explains the notification settings for newly found podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'What happens when a new episode of a podcast has been found.'**
  String get newEpisodeNotificationsHint;

  /// Label of the setting for whether to notify the user when podcast episodes are found.
  ///
  /// In en, this message translates to:
  /// **'Notify me when new podcast episodes are found'**
  String get newEpisodeNotificationsToggle;

  /// Label of the setting for what clicking the notification of new podcast episodes does.
  ///
  /// In en, this message translates to:
  /// **'When you click the notification'**
  String get newEpisodeClickAction;

  /// Choice for clicking the new-episode notification: it only goes away.
  ///
  /// In en, this message translates to:
  /// **'Do nothing'**
  String get newEpisodeClickNothing;

  /// Choice for clicking the new-episode notification: the episodes are added to the end of the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add the new episodes to the playlist'**
  String get newEpisodeClickEnqueue;

  /// Choice for clicking the new-episode notification: the episodes are added to the playlist and the first one plays.
  ///
  /// In en, this message translates to:
  /// **'Play the new episodes'**
  String get newEpisodeClickPlay;

  /// Label of the setting for where on the screen notifications appear.
  ///
  /// In en, this message translates to:
  /// **'Notification position'**
  String get notificationPosition;

  /// Summary of the chosen notification position. {position} is one of the notification position names.
  ///
  /// In en, this message translates to:
  /// **'Displayed {position}'**
  String notificationPositionDisplayed(String position);

  /// Notification position name: top left of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top left'**
  String get notificationPositionTopLeft;

  /// Notification position name: top center of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top center'**
  String get notificationPositionTopCenter;

  /// Notification position name: top right of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top right'**
  String get notificationPositionTopRight;

  /// Notification position name: bottom left of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom left'**
  String get notificationPositionBottomLeft;

  /// Notification position name: bottom center of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom center'**
  String get notificationPositionBottomCenter;

  /// Notification position name: bottom right of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom right'**
  String get notificationPositionBottomRight;

  /// Button that starts a tag lookup. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Look up tags...'**
  String get lookUpTagsEllipsis;

  /// Tooltip of the tag lookup button, explaining what it does.
  ///
  /// In en, this message translates to:
  /// **'Identify this song by its sound (AcoustID) and fetch its tags from MusicBrainz.'**
  String get lookUpTagsTooltip;

  /// Title of the tag lookup dialog.
  ///
  /// In en, this message translates to:
  /// **'Look Up Tags'**
  String get tagLookupTitle;

  /// Progress message while the song is fingerprinted and searched.
  ///
  /// In en, this message translates to:
  /// **'Fingerprinting the song and searching MusicBrainz...'**
  String get tagLookupSearching;

  /// Message shown when AcoustID doesn't recognize the recording.
  ///
  /// In en, this message translates to:
  /// **'AcoustID doesn\'t know this recording, so there are no tags to suggest.'**
  String get tagLookupNoMatch;

  /// Message shown when this build has no AcoustID API key, so lookup can't work.
  ///
  /// In en, this message translates to:
  /// **'Tag lookup isn\'t available in this build of Amped: it has no AcoustID API key.'**
  String get tagLookupMissingKey;

  /// Message shown when AcoustID rejects this build's API key.
  ///
  /// In en, this message translates to:
  /// **'AcoustID didn\'t accept this build\'s API key, so tags can\'t be looked up.'**
  String get tagLookupInvalidKey;

  /// Message shown when the file couldn't be fingerprinted. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'This file couldn\'t be fingerprinted: {error}'**
  String tagLookupFingerprintFailed(String error);

  /// Message shown when the lookup service is rate-limited or overloaded.
  ///
  /// In en, this message translates to:
  /// **'The lookup service is busy right now. Wait a moment, then try again.'**
  String get tagLookupBusy;

  /// Message shown when the lookup service can't be reached over the network.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the lookup service. Check your internet connection, then try again.'**
  String get tagLookupUnreachable;

  /// Instruction above the list of candidate releases in the tag lookup dialog.
  ///
  /// In en, this message translates to:
  /// **'Pick the release this file is from. Its tags go into the fields; nothing is saved until you press OK.'**
  String get tagLookupPickHint;

  /// Button that fills the editor fields with the chosen candidate's tags.
  ///
  /// In en, this message translates to:
  /// **'Use these tags'**
  String get tagLookupUse;

  /// Small label under the match percentage of a candidate, as in '87% match'. The number is shown separately.
  ///
  /// In en, this message translates to:
  /// **'match'**
  String get tagLookupMatchLabel;

  /// Candidate detail line with the album name. {album} is the album title.
  ///
  /// In en, this message translates to:
  /// **'Album: {album}'**
  String tagLookupAlbum(String album);

  /// Candidate detail line with a full release date. {date} is a date.
  ///
  /// In en, this message translates to:
  /// **'Released {date}'**
  String tagLookupReleasedOn(DateTime date);

  /// Candidate detail line with a release month. {date} is a month and year.
  ///
  /// In en, this message translates to:
  /// **'Released {date}'**
  String tagLookupReleasedMonth(DateTime date);

  /// Candidate detail line with only a release year. {year} is the year.
  ///
  /// In en, this message translates to:
  /// **'Released {year}'**
  String tagLookupReleasedYear(String year);

  /// Candidate detail line with track position and count. {track} is the track number, {total} the number of tracks.
  ///
  /// In en, this message translates to:
  /// **'Track {track} of {total}'**
  String tagLookupTrackOf(String track, String total);

  /// Candidate detail line with only the track number. {track} is the track number.
  ///
  /// In en, this message translates to:
  /// **'Track {track}'**
  String tagLookupTrack(String track);

  /// Candidate detail line with the disc number. {disc} is the disc number.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc}'**
  String tagLookupDisc(String disc);

  /// Message shown after a candidate's tags were filled into the editor.
  ///
  /// In en, this message translates to:
  /// **'Filled in from MusicBrainz. Press OK to save them.'**
  String get tagLookupApplied;

  /// Status shown after settings or tags were saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// Button that applies the chosen setting, such as a skin.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyAction;

  /// Line on the skins preferences page naming who made the active skin. {author} is the author's name.
  ///
  /// In en, this message translates to:
  /// **'By {author}'**
  String skinAuthor(String author);

  /// Line on the skins preferences page with the active skin's version. {version} is the version text the skin gives.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String skinVersion(String version);

  /// Hint under the active skin on the skins preferences page, pointing to where skins are picked and found.
  ///
  /// In en, this message translates to:
  /// **'Pick another skin under Installed, or find new ones under Browser.'**
  String get skinsSummaryHint;

  /// Heading above the active skin summary on the skins preferences page.
  ///
  /// In en, this message translates to:
  /// **'Active skin'**
  String get skinsActiveSection;

  /// Error shown when a chosen file isn't a skin. {name} is the file name.
  ///
  /// In en, this message translates to:
  /// **'{name} is not a skin.'**
  String skinNotValid(String name);

  /// Message shown when no preview image exists for a skin.
  ///
  /// In en, this message translates to:
  /// **'No preview is available for this skin.'**
  String get skinNoPreview;

  /// Heading of the panel with the comments a skin's author wrote, below the skin preview.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get skinComments;

  /// Prompt on the area where a skin file can be dropped or picked.
  ///
  /// In en, this message translates to:
  /// **'Drop a skin archive here, or tap to find one'**
  String get skinDropTarget;

  /// Heading of the skin options group in the modern skin settings.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get modernSettingsOptions;

  /// Heading of the color themes group in the modern skin settings.
  ///
  /// In en, this message translates to:
  /// **'Color Themes'**
  String get modernSettingsColorThemes;

  /// Message shown when a modern skin has no options.
  ///
  /// In en, this message translates to:
  /// **'This skin has no options.'**
  String get modernSettingsNoOptions;

  /// Name of the user-defined color theme.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get colorThemeCustom;

  /// Button that copies the selected color theme under a new name. The trailing ellipsis marks that a name is asked.
  ///
  /// In en, this message translates to:
  /// **'Clone...'**
  String get colorThemeClone;

  /// Label of the field for naming a color theme.
  ///
  /// In en, this message translates to:
  /// **'Theme name'**
  String get colorThemeNewName;

  /// Message shown when a modern skin has no color themes.
  ///
  /// In en, this message translates to:
  /// **'This skin has no color themes.'**
  String get colorThemeNoThemes;

  /// Label of the red slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorThemeRed;

  /// Label of the green slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorThemeGreen;

  /// Label of the blue slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorThemeBlue;

  /// Label of the grayscale setting of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get colorThemeGray;

  /// Grayscale setting value: no grayscale conversion.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get colorThemeGrayNone;

  /// Grayscale setting value: gray is taken from the brightest color channel.
  ///
  /// In en, this message translates to:
  /// **'Brightest channel'**
  String get colorThemeGrayBrightest;

  /// Grayscale setting value: gray is the average of the color channels.
  ///
  /// In en, this message translates to:
  /// **'Average of channels'**
  String get colorThemeGrayAverage;

  /// Label of the setting that boosts the theme's color intensity.
  ///
  /// In en, this message translates to:
  /// **'Boost'**
  String get colorThemeBoost;

  /// Title of the window that asks for the name and password of a network share (SMB, FTP or WebDAV server).
  ///
  /// In en, this message translates to:
  /// **'Sign in to network share'**
  String get remoteLoginTitle;

  /// Prompt above the fields of the network share sign-in window.
  ///
  /// In en, this message translates to:
  /// **'Enter the name and password for {server}:'**
  String remoteLoginPrompt(String server);

  /// Shown in the network share sign-in window when the saved or entered name and password were turned down.
  ///
  /// In en, this message translates to:
  /// **'The server did not accept the sign-in: {error}'**
  String remoteLoginFailed(String error);

  /// Label of the user name field of the network share sign-in window.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get remoteLoginUser;

  /// Label of the password field of the network share sign-in window.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get remoteLoginPassword;

  /// Confirmation button of the network share sign-in window.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get remoteLoginSignIn;

  /// Shown in the song title while a track is copied from a network share before it plays, when its size is known. The speed includes its unit, for example 3.1 MB.
  ///
  /// In en, this message translates to:
  /// **'Buffering {percent}% - {speed}/s - {elapsed} elapsed, {remaining} left'**
  String remoteBuffering(
    int percent,
    String speed,
    String elapsed,
    String remaining,
  );

  /// Shown in the song title while a track is copied from a network share before it plays, when its size is not known. Sizes include their unit, for example 3.1 MB.
  ///
  /// In en, this message translates to:
  /// **'Buffering {received} - {speed}/s - {elapsed} elapsed'**
  String remoteBufferingUnknown(String received, String speed, String elapsed);

  /// Preferences > Library: heading of the list of remote servers.
  ///
  /// In en, this message translates to:
  /// **'Remote sources'**
  String get libraryRemoteSources;

  /// Preferences > Remote sources: explanation under the heading.
  ///
  /// In en, this message translates to:
  /// **'Music, videos, podcasts and audiobooks from your servers and online accounts. They appear in the Media Library.'**
  String get libraryRemoteSourcesHint;

  /// Preferences > Remote sources: button that opens the list of kinds of source that can be added.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get libraryAddSource;

  /// Preferences > Remote sources: heading of the list of kinds of source.
  ///
  /// In en, this message translates to:
  /// **'Choose what to add'**
  String get libraryChooseSourceType;

  /// Preferences > Remote sources: heading of the form that adds a source.
  ///
  /// In en, this message translates to:
  /// **'Add {type}'**
  String libraryAddSourceTitle(String type);

  /// Preferences > Remote sources: heading of the form that edits a source.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String libraryEditSourceTitle(String name);

  /// Preferences > Remote sources: a kind of source.
  ///
  /// In en, this message translates to:
  /// **'Navidrome / Subsonic'**
  String get libraryTypeNavidrome;

  /// Preferences > Remote sources: a kind of source.
  ///
  /// In en, this message translates to:
  /// **'Podcast'**
  String get libraryTypePodcast;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Music from your Navidrome or Subsonic server'**
  String get libraryDescribeNavidrome;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Tracks and likes. Needs SoundCloud Pro'**
  String get libraryDescribeSoundCloud;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Music and videos from a Plex Media Server'**
  String get libraryDescribePlex;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Music and videos from a Jellyfin server'**
  String get libraryDescribeJellyfin;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Subscribe by searching or by RSS feed'**
  String get libraryDescribePodcast;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Podcasts and audiobooks from your server'**
  String get libraryDescribeAudiobookshelf;

  /// Preferences > Remote sources: asks before removing a source.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}? Its saved sign-in is forgotten.'**
  String libraryRemoveConfirm(String name);

  /// Media Library and Preferences > Remote sources: asks before removing an RSS podcast feed. Unlike other sources, a feed has no saved sign-in to forget.
  ///
  /// In en, this message translates to:
  /// **'Remove the feed {name}? Its episodes are no longer listed.'**
  String libraryRemoveFeedConfirm(String name);

  /// Preferences > Remote sources: button that returns to the previous view.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get libraryBack;

  /// Preferences > Remote sources: shown on a source whose tracks are loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get librarySourceLoading;

  /// Preferences > Remote sources: button that checks the server and adds the source.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get librarySourceConnect;

  /// Preferences > Remote sources: button that adds a podcast.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get librarySourceSubscribe;

  /// Preferences > Remote sources: label of a source's name field.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get librarySourceNameOptional;

  /// Preferences > Remote sources: hint in the podcast search field.
  ///
  /// In en, this message translates to:
  /// **'Podcast name or topic'**
  String get libraryPodcastSearchHint;

  /// Preferences > Remote sources: shown when a podcast search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No podcasts found.'**
  String get libraryPodcastNoResults;

  /// Preferences > Remote sources: shown between the podcast search and the address field.
  ///
  /// In en, this message translates to:
  /// **'Or enter the feed address yourself:'**
  String get libraryPodcastOrFeed;

  /// Preferences > Remote sources: shown after signing in at plex.tv.
  ///
  /// In en, this message translates to:
  /// **'Signed in to Plex. Check the server address, then connect.'**
  String get libraryPlexSignedIn;

  /// Preferences > Remote sources: shown under the Plex sign-in button.
  ///
  /// In en, this message translates to:
  /// **'Or enter the server address and token yourself:'**
  String get libraryPlexOrToken;

  /// Preferences > Remote sources: label of the field for the name to sign in with.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get librarySourceUser;

  /// Title of the window shown after the app crashed while starting.
  ///
  /// In en, this message translates to:
  /// **'Amped didn\'t finish starting'**
  String get startupRecoveryTitle;

  /// Explains what happened after the app crashed while starting.
  ///
  /// In en, this message translates to:
  /// **'The last start didn\'t finish, so Amped started with the Amped Classic skin. Your skin, {skin}, and your settings haven\'t been changed.'**
  String startupRecoveryMessage(String skin);

  /// Explains what resetting a skin's settings does.
  ///
  /// In en, this message translates to:
  /// **'If it keeps failing, you can reset the skin\'s settings: its options, window sizes, layout and color theme choice. Color themes you made are kept. A reset can\'t be undone.'**
  String get startupRecoveryResetHint;

  /// Button that clears the saved settings of the user's skin and puts it on again.
  ///
  /// In en, this message translates to:
  /// **'Reset skin and try'**
  String get startupRecoveryReset;

  /// Button that puts the user's skin back on after a failed start.
  ///
  /// In en, this message translates to:
  /// **'Try my skin again'**
  String get startupRecoveryRetry;

  /// Button that goes on with the built-in skin after a failed start.
  ///
  /// In en, this message translates to:
  /// **'Keep Amped Classic'**
  String get startupRecoveryKeep;

  /// Preferences > Library: label of the field for a podcast's RSS feed address.
  ///
  /// In en, this message translates to:
  /// **'RSS feed URL'**
  String get librarySourceFeedUrl;

  /// Preferences > Library: label of the field for an Audiobookshelf server's API token.
  ///
  /// In en, this message translates to:
  /// **'API token'**
  String get librarySourceApiToken;

  /// Preferences > Library: label of the field that searches the iTunes podcast directory.
  ///
  /// In en, this message translates to:
  /// **'Search iTunes'**
  String get librarySourcePodcastSearch;

  /// Preferences > Library: label of the field for a Plex server's X-Plex-Token.
  ///
  /// In en, this message translates to:
  /// **'Plex token'**
  String get librarySourceToken;

  /// Preferences > Library: button that opens plex.tv in the browser to sign in.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Plex'**
  String get librarySourcePlexSignIn;

  /// Preferences > Library: shown while the user approves the sign-in on the Plex website.
  ///
  /// In en, this message translates to:
  /// **'Waiting for plex.tv...'**
  String get librarySourcePlexWaiting;

  /// Preferences > Library > Plex: label of the choice of which Plex Home user to present as.
  ///
  /// In en, this message translates to:
  /// **'Present as'**
  String get librarySourcePlexUser;

  /// Preferences > Library > Plex: label of the field for the PIN of the chosen Plex Home user.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get librarySourcePlexPin;

  /// Preferences > Library: button that edits a remote source.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get libraryEditSource;

  /// Preferences > Library: button that removes a folder or remote source.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get libraryRemoveSource;

  /// Preferences > Library: label of a remote source's address field, such as https://music.example.com.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get librarySourceServer;

  /// Preferences > Library: hint of the password field when editing a source.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to keep the saved password'**
  String get librarySourcePasswordKeep;

  /// Preferences > Library: button that checks the server and saves the source.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get librarySourceSave;

  /// Preferences > Library: shown while the server is being contacted.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get librarySourceChecking;

  /// Preferences > Library: heading of the notice on the SoundCloud form saying the feature needs a SoundCloud Pro subscription.
  ///
  /// In en, this message translates to:
  /// **'SoundCloud Pro subscribers only'**
  String get librarySoundCloudProOnly;

  /// Preferences > Library: how to register a SoundCloud application and get an API key. Lines are separated by newlines.
  ///
  /// In en, this message translates to:
  /// **'SoundCloud only gives application keys to Pro subscribers (Artist Pro), so you bring your own key:\n1. Subscribe to SoundCloud Pro, then open soundcloud.com/you/apps (or follow developers.soundcloud.com/docs/building-with-ai).\n2. Register a new application, with any name and description.\n3. Copy its Client ID and Client Secret into the fields below.\n4. Enter the address of the profile whose public tracks and likes you want to browse, such as https://soundcloud.com/artist. To browse your own library instead, tick the sign-in option and add the redirect URI it shows to the application.\nThe secret is kept in your system\'s secure storage.'**
  String get librarySoundCloudInstructions;

  /// Preferences > Library: label of the SoundCloud profile address field, such as https://soundcloud.com/artist.
  ///
  /// In en, this message translates to:
  /// **'Profile URL'**
  String get librarySoundCloudProfile;

  /// Preferences > Library: label of the SoundCloud application's client id field.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get librarySoundCloudClientId;

  /// Preferences > Library: label of the SoundCloud application's client secret field.
  ///
  /// In en, this message translates to:
  /// **'Client Secret'**
  String get librarySoundCloudClientSecret;

  /// Preferences > Library: hint of the client secret field when editing a SoundCloud source.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to keep the saved secret'**
  String get librarySoundCloudSecretKeep;

  /// Preferences > Library: checkbox on the SoundCloud form. Ticked, the library of the signed-in user is shown instead of a profile's public tracks.
  ///
  /// In en, this message translates to:
  /// **'Sign in with SoundCloud in my browser (my own tracks and likes)'**
  String get librarySoundCloudBrowserSignIn;

  /// Preferences > Library: shown under the browser sign-in checkbox of the SoundCloud form. {address} is a web address on this computer.
  ///
  /// In en, this message translates to:
  /// **'For this, add {address} as a redirect URI of your SoundCloud application first. Your browser opens to approve the sign-in when you save.'**
  String librarySoundCloudRedirectHint(String address);

  /// Preferences > Library: shown on the save button while the user approves a sign-in in their browser.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the browser...'**
  String get librarySourceWaitingForBrowser;

  /// Phone and tablet app: button that picks a skin file to install.
  ///
  /// In en, this message translates to:
  /// **'Import skin'**
  String get mobileImportSkin;

  /// Phone and tablet app: shown when a modern or Audacious skin is picked.
  ///
  /// In en, this message translates to:
  /// **'This skin only works in Amped for desktop. Phones and tablets show classic (.wsz) and Bamp skins.'**
  String get mobileSkinNeedsDesktop;

  /// Phone and tablet app: title of the dialog shown for a skin only the desktop app can show.
  ///
  /// In en, this message translates to:
  /// **'Use the desktop app'**
  String get mobileSkinNeedsDesktopTitle;

  /// Phone and tablet app: shown when the picked file is not a skin.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t a skin Amped can open.'**
  String get mobileNotASkin;

  /// Phone and tablet app: shown for a control whose feature only the desktop app has.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t available on phones and tablets yet.'**
  String get mobileNotAvailable;

  /// Phone and tablet app: shown when picked files were left out of the playlist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file wasn\'t added: videos and some audio formats don\'t play on phones and tablets.} other{{count} files weren\'t added: videos and some audio formats don\'t play on phones and tablets.}}'**
  String mobileUnsupportedFiles(int count);

  /// Phone and tablet app: shown when picked files could not be copied into the app.
  ///
  /// In en, this message translates to:
  /// **'The file couldn\'t be added.'**
  String get mobileImportFailed;

  /// Phone and tablet app: title of the Preferences page.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get mobilePreferencesTitle;

  /// Phone and tablet app: shown for a track, artist or album without a name.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get mobileUnknownName;

  /// Phone and tablet app: the library's search field.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get mobileSearchHint;

  /// Phone and tablet app: library button that plays every track listed.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get mobilePlayAll;

  /// Phone and tablet app: library button that adds every track listed to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add all'**
  String get mobileAddAll;

  /// Phone and tablet app: tooltip of a library track's button.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get mobileAddToPlaylist;

  /// Phone and tablet app: under a group in the library.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String mobileTrackCount(int count);

  /// Phone and tablet app: message after adding from the library.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track added to the playlist} other{{count} tracks added to the playlist}}'**
  String mobileAddedToPlaylist(int count);

  /// Android: name of the media notification's channel in the system settings.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get mobileNotificationChannel;

  /// Phone and tablet app: under the Remote sources heading.
  ///
  /// In en, this message translates to:
  /// **'Music, podcasts and audiobooks from this device, your servers and online accounts. They appear in the Media Library.'**
  String get mobileRemoteSourcesHint;

  /// Phone and tablet app: what a Plex source brings.
  ///
  /// In en, this message translates to:
  /// **'Music from a Plex Media Server'**
  String get mobileDescribePlex;

  /// Phone and tablet app: what a Jellyfin source brings.
  ///
  /// In en, this message translates to:
  /// **'Music from a Jellyfin server'**
  String get mobileDescribeJellyfin;

  /// Phone and tablet app: tooltip of the library's button that lists tracks by rating.
  ///
  /// In en, this message translates to:
  /// **'Top rated first'**
  String get mobileTopRatedFirst;

  /// Phone and tablet app: message when a server refuses a rating.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t save the rating.'**
  String get mobileRatingFailed;

  /// Phone and tablet app: title of the saved playlists page.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get mobilePlaylists;

  /// Phone and tablet app: shown when no playlist is saved.
  ///
  /// In en, this message translates to:
  /// **'No saved playlists yet. Save the current one from the playlist\'s List button or the Media Library\'s Playlists tab.'**
  String get mobileNoSavedPlaylists;

  /// Phone and tablet app: button that imports a playlist file.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get mobileImportPlaylist;

  /// Phone and tablet app: message after saving a playlist.
  ///
  /// In en, this message translates to:
  /// **'Saved “{name}”'**
  String mobilePlaylistSaved(String name);

  /// Phone and tablet app: message when saving an empty playlist.
  ///
  /// In en, this message translates to:
  /// **'The playlist is empty.'**
  String get mobilePlaylistEmpty;

  /// Phone and tablet app: message when an imported playlist has no reachable entry.
  ///
  /// In en, this message translates to:
  /// **'Nothing in that playlist can be played on this device.'**
  String get mobileNothingInPlaylist;

  /// Phone and tablet app: message after importing a playlist with unreachable entries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry couldn\'t be found on this device.} other{{count} entries couldn\'t be found on this device.}}'**
  String mobileSkippedEntries(int count);

  /// Phone and tablet app: the library's button that adds a source.
  ///
  /// In en, this message translates to:
  /// **'Add a media source'**
  String get mobileAddMediaSource;

  /// Phone and tablet app: heading of the sources page.
  ///
  /// In en, this message translates to:
  /// **'Media sources'**
  String get mobileMediaSources;

  /// Android app: kind of source that is a folder.
  ///
  /// In en, this message translates to:
  /// **'Folder on this device'**
  String get mobileFolderSource;

  /// Android app: what a folder source brings.
  ///
  /// In en, this message translates to:
  /// **'Music in a folder, kept up to date as it changes'**
  String get mobileFolderSourceHint;

  /// iOS app: kind of source that is the Music app's library.
  ///
  /// In en, this message translates to:
  /// **'Music library'**
  String get mobileMusicLibrary;

  /// iOS app: what the Music library source brings.
  ///
  /// In en, this message translates to:
  /// **'The songs in this device\'s Music app'**
  String get mobileMusicLibraryHint;

  /// iOS app: name of the Music library source.
  ///
  /// In en, this message translates to:
  /// **'Music on this device'**
  String get mobileOnThisDevice;

  /// Phone and tablet app: row at the end of the Media Library source list that opens the add-source flow.
  ///
  /// In en, this message translates to:
  /// **'Add source...'**
  String get mobileAddSourceRow;

  /// Phone and tablet app: row in the list of device folders that opens the folder picker.
  ///
  /// In en, this message translates to:
  /// **'Add folder...'**
  String get mobileAddFolderRow;

  /// Phone and tablet app: confirmation text when removing a folder from the Media Library. {name} is the folder name.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the Media Library? Its files stay on this device.'**
  String mobileRemoveFolderConfirm(String name);

  /// Phone and tablet app: label of the preferences row that opens the source manager.
  ///
  /// In en, this message translates to:
  /// **'Manage sources'**
  String get mobileManageSources;

  /// Phone and tablet app: secondary text under the Manage sources row in preferences.
  ///
  /// In en, this message translates to:
  /// **'Add, edit or remove where your music, podcasts and audiobooks come from'**
  String get mobileManageSourcesHint;

  /// iOS app: empty-state message when the device's Music library has no songs.
  ///
  /// In en, this message translates to:
  /// **'There are no songs in this device\'s Music app yet.'**
  String get mobileMusicLibraryEmpty;

  /// iOS app: row that opens Settings when the Music library was refused.
  ///
  /// In en, this message translates to:
  /// **'Allow access to your music'**
  String get mobileAllowMusic;

  /// Phone and tablet app: shown when access to music was refused.
  ///
  /// In en, this message translates to:
  /// **'Amped needs permission to read your music.'**
  String get mobileNeedsAccess;

  /// macOS app: shown in the song title when a track can't be played because macOS refused Amped access to its folder.
  ///
  /// In en, this message translates to:
  /// **'Amped isn\'t allowed to read \"{folder}\". Allow it in System Settings > Privacy & Security > Files and Folders.'**
  String macFolderAccessNeeded(String folder);

  /// Phone and tablet app: button that opens the system's settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get mobileSettings;

  /// Phone and tablet app: message after picking a folder.
  ///
  /// In en, this message translates to:
  /// **'There\'s no music Amped can play in that folder.'**
  String get mobileNoMusicInFolder;

  /// Android app: message after picking a folder the app can't reach.
  ///
  /// In en, this message translates to:
  /// **'That folder can\'t be read. Pick one in this device\'s own storage.'**
  String get mobileFolderUnreadable;

  /// iOS app: message after copying a folder.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file couldn\'t be copied.} other{{count} files couldn\'t be copied.}}'**
  String mobileFilesFailed(int count);

  /// Phone and tablet app: Media Library switch that makes taps select several rows.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get mlTouchSelect;

  /// Phone and tablet app: Media Library button that clears the selection, shown in place of All once every track listed is selected.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get mlTouchNone;

  /// Phone and tablet app: Media Library button that selects every track listed.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mlTouchAll;

  /// Phone and tablet app: Media Library button that empties the search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get mlTouchClearSearch;

  /// Phone and tablet app: what the Media Library window's close button does, for screen readers.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get mlTouchClose;

  /// Phone app: Media Library button, beside the search field, that opens the sheet with the layout, sort and filters.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get mlTouchView;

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

  /// Phone app: label of the icon beside the Sort by heading in the Media Library's View sheet, shown while sorted descending; tapping it reverses the order.
  ///
  /// In en, this message translates to:
  /// **'Sort ascending'**
  String get mlTouchSortAscending;

  /// Phone app: label of the icon beside the Sort by heading in the Media Library's View sheet, shown while sorted ascending; tapping it reverses the order.
  ///
  /// In en, this message translates to:
  /// **'Sort descending'**
  String get mlTouchSortDescending;

  /// Phone app: heading in the Media Library's View sheet above the filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get mlTouchViewFilters;

  /// Phone app: Media Library bar that says how many rows are selected while selecting.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String mlTouchSelectedCount(int count);

  /// Phone app: Media Library Details sheet with several tracks selected: which of them is shown, as in 2 of 3.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String mlDetailsPage(int index, int count);

  /// Phone and tablet app: button under the tracks of a saved playlist that adds the tracks in the player's playlist to it.
  ///
  /// In en, this message translates to:
  /// **'Add tracks'**
  String get mlPlaylistAddShort;

  /// Phone and tablet app: button under the tracks of a saved playlist that removes the selected tracks from it.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get mlPlaylistRemoveShort;

  /// Phone and tablet app: what a saved playlist without tracks says in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this playlist yet. Enqueue tracks in the player and tap Add, or long-press tracks in the library and choose Add to playlist.'**
  String get mlPlaylistEmptyHint;

  /// Phone and tablet app: message when saving the player's playlist as a saved playlist and it has no tracks.
  ///
  /// In en, this message translates to:
  /// **'Nothing to save: the player\'s playlist is empty. Enqueue some tracks first.'**
  String get mobileSaveQueueEmpty;

  /// Phone and tablet app: message when adding the player's playlist to a saved playlist and it has no tracks.
  ///
  /// In en, this message translates to:
  /// **'Nothing to add: the player\'s playlist is empty. Enqueue some tracks first.'**
  String get mobileAddQueueEmpty;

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

  /// Phone app: Media Library button that ends selecting several rows.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get mlTouchDone;

  /// Phone and tablet app: menu entry for tracks of a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get mobileRemoveFromPlaylist;

  /// Phone and tablet app: menu entry that moves tracks up in a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get mobileMoveUp;

  /// Phone and tablet app: menu entry that moves tracks down in a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get mobileMoveDown;

  /// Phone and tablet app: visualizer option that picks a preset file to add.
  ///
  /// In en, this message translates to:
  /// **'Import Visualizer Preset (.ampvis)...'**
  String get mobileImportVisPreset;

  /// Phone and tablet app: message after a visualizer preset file was added.
  ///
  /// In en, this message translates to:
  /// **'Added the preset \"{name}\".'**
  String mobilePresetAdded(String name);

  /// Phone and tablet app: message when a picked or opened file is no visualizer preset.
  ///
  /// In en, this message translates to:
  /// **'{file} isn\'t a visualizer preset.'**
  String mobileNotAPreset(String file);

  /// Phone and tablet app: message when importing, opening, exporting or sharing a visualizer preset fails.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong with the preset file.'**
  String get mobilePresetFailed;

  /// Phone and tablet app: name of the share button beside a visualizer the user added.
  ///
  /// In en, this message translates to:
  /// **'Share {name}'**
  String visShareNamed(String name);

  /// Phone and tablet app: name of the cog button beside a visualizer in the list.
  ///
  /// In en, this message translates to:
  /// **'Settings for {name}'**
  String visSettingsFor(String name);

  /// Phone and tablet app: name a screen reader announces for the first-run guide.
  ///
  /// In en, this message translates to:
  /// **'Getting started'**
  String get mobileMenuGuideTitle;

  /// Phone and tablet app: first-run guide text beside the highlighted top-left button of the main window.
  ///
  /// In en, this message translates to:
  /// **'Tap this button to open the main menu.'**
  String get mobileMenuGuideMessage;

  /// Phone and tablet app: what a screen reader calls the main window's menu button, also while the first-run guide highlights it.
  ///
  /// In en, this message translates to:
  /// **'Open the main menu'**
  String get mobileMainMenuButton;

  /// Phone and tablet app: About screen entry that shows the first-run guide again.
  ///
  /// In en, this message translates to:
  /// **'Show feature guide'**
  String get mobileShowFeatureGuide;

  /// Phone and tablet app: button that closes the first-run guide after its last step.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get mobileMenuGuideDismiss;

  /// Phone and tablet app: which step of the first-run guide shows.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String mobileMenuGuideStep(int step, int total);

  /// Phone and tablet app: button that goes on to the first-run guide's next step.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get mobileMenuGuideNext;

  /// Phone and tablet app: button that closes the first-run guide before its last step.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get mobileMenuGuideSkip;

  /// Phone and tablet app: first-run guide text about the playback speed slider, beside the highlighted slider of the main window.
  ///
  /// In en, this message translates to:
  /// **'Drag this slider to change the playback speed, from 0.5x to 3x. Double-tap it to go back to normal speed.'**
  String get mobileMenuGuideSpeed;

  /// Phone and tablet app: first-run guide text added when the skin's main window has no playback speed slider to point at.
  ///
  /// In en, this message translates to:
  /// **'The current skin has no speed slider in its main window.'**
  String get mobileMenuGuideNoSpeed;

  /// Phone and tablet app: first-run guide text about moving the player's windows.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold a window\'s title bar, then drag to reorder the windows.'**
  String get mobileMenuGuideMove;

  /// Phone and tablet app: first-run guide text about the grip that resizes a window, beside the highlighted grip.
  ///
  /// In en, this message translates to:
  /// **'Some windows, such as the playlist, have a resize grip in the bottom-right corner. Touch it, then drag to resize the window.'**
  String get mobileMenuGuideResize;

  /// Phone and tablet app: first-run guide text added when the closed or shaded playlist has no resize corner to point at.
  ///
  /// In en, this message translates to:
  /// **'The playlist has that corner while it is open and not shaded.'**
  String get mobileMenuGuideNoCorner;

  /// Phone and tablet app: first-run guide text about shading, beside the highlighted title bar of the main window.
  ///
  /// In en, this message translates to:
  /// **'Double-tap a title bar to shade the window down to that bar, and again to bring it back. This works on the main window, equalizer and playlist.'**
  String get mobileMenuGuideShade;

  /// Phone and tablet app: first-run guide text about where a shaded window takes the double tap.
  ///
  /// In en, this message translates to:
  /// **'On a shaded window, double-tap near the left end of its bar.'**
  String get mobileMenuGuideShaded;

  /// Phone and tablet app: title of the file info page when several tracks are picked. {current} is the position of this track among the {total} picked.
  ///
  /// In en, this message translates to:
  /// **'File Info ({current} of {total})'**
  String mobileFileInfoProgress(int current, int total);

  /// Phone and tablet app: button on a track's details page that goes on to the next picked track.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get mobileFileInfoNext;

  /// Preferences page and its tree entry: the folders, servers and online accounts the Media Library lists.
  ///
  /// In en, this message translates to:
  /// **'Media Sources'**
  String get libraryMediaSources;

  /// Explains the Media Sources page.
  ///
  /// In en, this message translates to:
  /// **'Folders on this computer, and music, videos, podcasts and audiobooks from your servers and online accounts. They appear in the Media Library.'**
  String get libraryMediaSourcesHint;

  /// Heading above the list of sources on the Media Sources page.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get librarySourcesSection;

  /// A kind of source to add: a folder on this computer.
  ///
  /// In en, this message translates to:
  /// **'Local Folder'**
  String get libraryLocalFolder;

  /// Explains the Local Folder kind of source.
  ///
  /// In en, this message translates to:
  /// **'Audio files in a folder on this computer. They are added to the Local source, and removed from it again when they are deleted.'**
  String get libraryLocalFolderHint;

  /// Asks to confirm removing a local folder; {name} is the folder.
  ///
  /// In en, this message translates to:
  /// **'Stop watching {name}? Its files stay where they are, but leave the Local source.'**
  String libraryRemoveFolderConfirm(String name);

  /// Explains the Media Library preferences page.
  ///
  /// In en, this message translates to:
  /// **'How the Media Library sorts and filters. It remembers what you pick there, and what you pick here changes it too.'**
  String get mediaLibraryPrefsHint;

  /// Heading of the video sorting and filtering preferences.
  ///
  /// In en, this message translates to:
  /// **'Movies and TV shows'**
  String get mediaLibraryPrefsVideos;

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

  /// Subtitle of the crossfade switch in Preferences: what crossfading does.
  ///
  /// In en, this message translates to:
  /// **'The end of one track fades out as the next fades in, with no gap between them.'**
  String get crossfadeHint;

  /// Subtitle of the time remaining switch in Preferences: what the time display shows when it is on.
  ///
  /// In en, this message translates to:
  /// **'Shows how much of the track is left, counting down, instead of how much has played.'**
  String get timeRemainingHint;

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

  /// Label of the control that picks whether a list is sorted ascending or descending.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get mediaLibraryPrefsSortOrder;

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

  /// A source's address answered, but not as the named kind of server would. {service} is the server software, such as Plex or Jellyfin.
  ///
  /// In en, this message translates to:
  /// **'That is not a {service} server.'**
  String sourceNotAServer(String service);

  /// Why a source failed: nothing came back in time.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer.'**
  String get sourceNoAnswer;

  /// Why a source failed: nothing came back from the named service in time.
  ///
  /// In en, this message translates to:
  /// **'{service} did not answer.'**
  String sourceNoAnswerFrom(String service);

  /// Why signing in to a source failed: the answer held no access token.
  ///
  /// In en, this message translates to:
  /// **'The server sent no access token.'**
  String get sourceNoAccessToken;

  /// Why signing in to a source failed: the named service's answer held no access token.
  ///
  /// In en, this message translates to:
  /// **'{service} sent no access token.'**
  String sourceNoAccessTokenFrom(String service);

  /// Why signing in to a source failed: its client id or secret was refused.
  ///
  /// In en, this message translates to:
  /// **'The server refused the sign-in. Check the client id and secret.'**
  String get sourceRefusedCredentials;

  /// Why signing in to a source failed: the named service refused its client id or secret.
  ///
  /// In en, this message translates to:
  /// **'{service} refused the client id or secret.'**
  String sourceRefusedCredentialsBy(String service);

  /// Why a source failed: its saved token was refused.
  ///
  /// In en, this message translates to:
  /// **'The server refused the token.'**
  String get sourceTokenRefused;

  /// Why a source failed: the server refused the sign-in.
  ///
  /// In en, this message translates to:
  /// **'The server refused the sign-in.'**
  String get sourceSignInRefused;

  /// Why a source failed: the named service refused the sign-in.
  ///
  /// In en, this message translates to:
  /// **'{service} refused the sign-in.'**
  String sourceSignInRefusedBy(String service);

  /// Why signing in to a source failed.
  ///
  /// In en, this message translates to:
  /// **'The server refused the user name or password.'**
  String get sourcePasswordRefused;

  /// Why a source failed: the server said it had an error without saying which.
  ///
  /// In en, this message translates to:
  /// **'The server reported an error.'**
  String get sourceReportedError;

  /// Why a source failed: the server's own error code.
  ///
  /// In en, this message translates to:
  /// **'The server reported error {code}.'**
  String sourceReportedErrorCode(String code);

  /// Why switching to a Plex Home user failed.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN for that user.'**
  String get sourceWrongPin;

  /// Why a source failed: what was asked for is not on the named service.
  ///
  /// In en, this message translates to:
  /// **'Not found on {service}.'**
  String sourceNotFound(String service);

  /// Why a source failed: the named service asked to slow down.
  ///
  /// In en, this message translates to:
  /// **'{service}\'s rate limit was reached. Try again later.'**
  String sourceRateLimited(String service);

  /// Why a source failed: too many redirects.
  ///
  /// In en, this message translates to:
  /// **'The server sent the request on too many times.'**
  String get sourceTooManyRedirects;

  /// Why a source failed: a redirect to another host.
  ///
  /// In en, this message translates to:
  /// **'The server sent the request to a different host, which is refused.'**
  String get sourceUnexpectedRedirect;

  /// Why a SoundCloud track did not play.
  ///
  /// In en, this message translates to:
  /// **'That track can\'t be streamed.'**
  String get sourceCannotStream;

  /// Why adding a SoundCloud source failed.
  ///
  /// In en, this message translates to:
  /// **'That is not a SoundCloud profile.'**
  String get sourceNotAProfile;

  /// Why adding a podcast failed.
  ///
  /// In en, this message translates to:
  /// **'That is not a feed of episodes.'**
  String get sourceNotAFeed;

  /// Why a podcast or audiobook episode did not play. {id} is the episode's id.
  ///
  /// In en, this message translates to:
  /// **'Unknown episode: {id}'**
  String sourceUnknownEpisode(String id);

  /// Why a Plex action failed.
  ///
  /// In en, this message translates to:
  /// **'The item is not in the Plex library.'**
  String get sourceNotInLibrary;

  /// Why signing in with Plex failed.
  ///
  /// In en, this message translates to:
  /// **'plex.tv gave no sign-in code.'**
  String get sourceNoSignInCode;

  /// Why switching Plex Home user failed.
  ///
  /// In en, this message translates to:
  /// **'plex.tv gave no token for that user.'**
  String get sourceNoUserToken;

  /// Why signing in with the browser failed.
  ///
  /// In en, this message translates to:
  /// **'The sign-in took too long.'**
  String get sourceSignInTookTooLong;

  /// Why a source failed: its saved sign-in ran out.
  ///
  /// In en, this message translates to:
  /// **'The sign-in expired. Sign in again.'**
  String get sourceSignInExpired;

  /// Why signing in with the browser failed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser.'**
  String get sourceCannotOpenBrowser;

  /// Why signing in with the browser failed. {port} is a port number.
  ///
  /// In en, this message translates to:
  /// **'Port {port} is in use, so the browser can\'t send the sign-in back.'**
  String sourcePortInUse(String port);

  /// Why a source failed. {source} is its name.
  ///
  /// In en, this message translates to:
  /// **'No saved password for {source}.'**
  String sourceNoSavedPassword(String source);

  /// Why a track of a source did not play. {location} is where the track was.
  ///
  /// In en, this message translates to:
  /// **'The source of {location} was removed.'**
  String sourceRemoved(String location);

  /// Why a source failed: the server refused a request. {answer} is its status and reason, such as 400 Bad Request; {request} is the part of the address that was asked for, or none.
  ///
  /// In en, this message translates to:
  /// **'{request, select, none{The server answered {answer}.} other{The server answered {answer} to {request}.}}'**
  String sourceServerAnswered(String answer, String request);

  /// Added after the server answered 400 Bad Request.
  ///
  /// In en, this message translates to:
  /// **'Check the address: its http or https, and its port. Behind a reverse proxy, the proxy may have refused the request.'**
  String get sourceHintBadRequest;

  /// Added after the server answered 404 Not Found.
  ///
  /// In en, this message translates to:
  /// **'Check the address; nothing is there.'**
  String get sourceHintNotFound;

  /// Added after the server answered with an error of its own.
  ///
  /// In en, this message translates to:
  /// **'The server has a problem; try again later.'**
  String get sourceHintServerError;

  /// Why a file's tags can't be read or written: the editor does not open this kind of file.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type'**
  String get tagProblemUnsupportedFileType;

  /// Why tags can't be written to an Ogg file: it holds a codec that is not Vorbis, Opus, Speex or FLAC.
  ///
  /// In en, this message translates to:
  /// **'Unsupported Ogg codec'**
  String get tagProblemUnsupportedOggCodec;

  /// Why tags can't be written to an Ogg file: its headers are laid out in a way the editor can't rewrite.
  ///
  /// In en, this message translates to:
  /// **'Unusual Ogg header layout'**
  String get tagProblemUnusualOggLayout;

  /// Why tags can't be written to an Ogg file: it holds more than one stream.
  ///
  /// In en, this message translates to:
  /// **'Multiplexed Ogg streams aren\'t supported'**
  String get tagProblemMultiplexedOgg;

  /// Why tags can't be written to an Ogg FLAC file.
  ///
  /// In en, this message translates to:
  /// **'Block too large for Ogg FLAC'**
  String get tagProblemOggBlockTooLarge;

  /// Why tags can't be written to a FLAC file.
  ///
  /// In en, this message translates to:
  /// **'Comments too large for FLAC'**
  String get tagProblemFlacCommentsTooLarge;

  /// Why a picture can't be written to a FLAC file.
  ///
  /// In en, this message translates to:
  /// **'Picture too large for FLAC'**
  String get tagProblemFlacPictureTooLarge;

  /// Why a network location can't be opened. {scheme} is the part of the address before the colon, such as ftp.
  ///
  /// In en, this message translates to:
  /// **'Unsupported address scheme: {scheme}'**
  String sourceUnsupportedScheme(String scheme);

  /// Why a network location can't be played. {location} is the address.
  ///
  /// In en, this message translates to:
  /// **'Not a file on a network share: {location}'**
  String sourceNotAFile(String location);

  /// Why a file on a network share can't be opened. {path} is where it was looked for.
  ///
  /// In en, this message translates to:
  /// **'{path} was not found.'**
  String sourceFileNotFound(String path);

  /// Why a network share can't be opened. {location} is its address and {reason} what the system said.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to {location}: {reason}'**
  String sourceCannotConnect(String location, String reason);

  /// Why a song of the phone's music library did not play.
  ///
  /// In en, this message translates to:
  /// **'The song can\'t be read from the library.'**
  String get sourceCannotReadSong;

  /// Line under the Updates page title.
  ///
  /// In en, this message translates to:
  /// **'When Amped looks for a new version, and what it does when it finds one.'**
  String get updatePreferencesHint;

  /// Line under the Notifications page title.
  ///
  /// In en, this message translates to:
  /// **'What Amped tells you about, and where those messages show.'**
  String get notificationsPreferencesHint;

  /// Line under the System Tray page title.
  ///
  /// In en, this message translates to:
  /// **'How Amped sits in the menu bar or tray, and what its mini player shows.'**
  String get systemTrayPreferencesHint;

  /// Line under the Installed skins page title.
  ///
  /// In en, this message translates to:
  /// **'Pick the skin that is on, change its settings, or remove skins you no longer use.'**
  String get skinsInstalledHint;

  /// Line under the Browser skins page title.
  ///
  /// In en, this message translates to:
  /// **'Search the skin archive and install what you find.'**
  String get skinsOnlineHint;

  /// Line under the Visualizers page title.
  ///
  /// In en, this message translates to:
  /// **'Pick the visualizer that plays, tune its settings, or make your own in the studio.'**
  String get visualizersHint;

  /// Line under the Audio page title.
  ///
  /// In en, this message translates to:
  /// **'How music and other audio start, fade and play back.'**
  String get audioPreferencesHint;

  /// Line under the Video page title.
  ///
  /// In en, this message translates to:
  /// **'How video starts, resumes and plays back.'**
  String get videoPreferencesHint;

  /// Tooltip of the section header on the phone's Preferences, which opens a menu of the sections to jump to.
  ///
  /// In en, this message translates to:
  /// **'Jump to a section'**
  String get mobilePreferencesJumpTo;

  /// Line under the Media Sources page title.
  ///
  /// In en, this message translates to:
  /// **'The folders and servers Amped plays your media from.'**
  String get libraryMediaSourcesPageHint;

  /// Heading of the group of sources that are on this device, such as folders.
  ///
  /// In en, this message translates to:
  /// **'Local sources'**
  String get libraryLocalSources;

  /// Line under the Local sources heading.
  ///
  /// In en, this message translates to:
  /// **'Folders and libraries on this device. They appear in the Media Library.'**
  String get libraryLocalSourcesHint;

  /// One line under Audio in the phone Preferences section menu.
  ///
  /// In en, this message translates to:
  /// **'Resuming, crossfade and time display'**
  String get mobilePreferencesAudioSummary;

  /// One line under Media Library in the phone Preferences section menu.
  ///
  /// In en, this message translates to:
  /// **'How the library sorts and filters'**
  String get mobilePreferencesLibrarySummary;

  /// One line under Media Sources in the phone Preferences section menu.
  ///
  /// In en, this message translates to:
  /// **'Folders, servers and online accounts'**
  String get mobilePreferencesSourcesSummary;

  /// Heading of the box of a podcast source's settings about notifications of its new episodes.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get sourceNotificationSettingsTitle;

  /// Switch in a podcast source's settings: whether a notification says that a refresh found new episodes of it.
  ///
  /// In en, this message translates to:
  /// **'Notify about new episodes'**
  String get sourceNotifyNewEpisodes;

  /// Explains the switch for notifying about new episodes of one podcast: the app's own and the system's notification settings still apply.
  ///
  /// In en, this message translates to:
  /// **'If notifications of new episodes are turned off in Preferences or in the system, you won\'t get any, whatever this is set to.'**
  String get sourceNotifyNewEpisodesHint;

  /// Preferences > Remote sources > podcast: title of the group of offline download settings.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get sourceDownloadSettingsTitle;

  /// Preferences > Remote sources > podcast: switch that downloads new episodes for offline listening.
  ///
  /// In en, this message translates to:
  /// **'Automatically download new episodes'**
  String get sourceAutoDownload;

  /// Preferences > Remote sources > podcast: explains the automatic download switch.
  ///
  /// In en, this message translates to:
  /// **'New episodes are saved on this device when the podcast is refreshed.'**
  String get sourceAutoDownloadHint;

  /// Preferences > Remote sources > podcast: switch that deletes a downloaded episode from the device once it counts as played.
  ///
  /// In en, this message translates to:
  /// **'Delete episodes once listened to'**
  String get sourceDeleteListened;

  /// Preferences > Remote sources > podcast: explains the switch that deletes listened episodes.
  ///
  /// In en, this message translates to:
  /// **'Saves space. Episodes count as listened as set under Playback; they can be downloaded again.'**
  String get sourceDeleteListenedHint;

  /// Preferences > Remote sources > podcast: label of the choice of how many automatically downloaded episodes stay on disk.
  ///
  /// In en, this message translates to:
  /// **'Episodes to keep'**
  String get sourceKeepEpisodes;

  /// Preferences > Remote sources > podcast: choice that never deletes automatically downloaded episodes.
  ///
  /// In en, this message translates to:
  /// **'Keep all'**
  String get sourceKeepAllEpisodes;

  /// Media Library context menu entry that saves the selected remote items for offline listening. {count} is how many items will be downloaded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Download} other{Download {count} items}}'**
  String mlMenuDownload(int count);

  /// Media Library context menu entry that saves the selected remote items for offline listening, with the space they will take. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Download ({size})} other{Download {count} items ({size})}}'**
  String mlMenuDownloadSized(int count, String size);

  /// Media Library context menu entry that deletes the offline copies of the selected items.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get mlMenuRemoveDownload;

  /// Title of the screen that lists the items saved for offline listening.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTitle;

  /// Shown on the downloads screen when no item is downloaded.
  ///
  /// In en, this message translates to:
  /// **'Nothing is downloaded.'**
  String get downloadsEmpty;

  /// Downloads screen: the total space the downloads use. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'Using {size}'**
  String downloadsTotal(String size);

  /// Downloads screen: tooltip of the button that deletes one download.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get downloadsDelete;

  /// Downloads screen: tooltip of the button that tries a failed download again.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get downloadsRetry;

  /// Downloads screen: tooltip of the button that cancels a download in progress.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get downloadsCancel;

  /// Downloads screen: status of a download that failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadsFailed;

  /// Downloads screen: status of a download that waits for its turn.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get downloadsQueued;

  /// Downloads screen: status of a download the user paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get downloadsPaused;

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

  /// Preferences > Remote sources > podcast: choice of how many episodes to keep.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Newest episode} other{Newest {count} episodes}}'**
  String sourceKeepEpisodesCount(int count);

  /// Preferences > Downloads: a line under the page's header, and the subtitle of the link to the downloads on a phone.
  ///
  /// In en, this message translates to:
  /// **'Songs and episodes saved on this device for offline listening.'**
  String get downloadsHint;

  /// Preferences > Remote sources: asks before removing a podcast, which has no sign-in.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String libraryRemovePodcastConfirm(String name);

  /// Preferences > Remote sources: asks before removing a podcast that has downloaded episodes. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}? Its {count, plural, =1{downloaded episode} other{{count} downloaded episodes}} ({size}) will be deleted too.'**
  String libraryRemovePodcastDownloadsConfirm(
    String name,
    int count,
    String size,
  );

  /// Podcast settings > Downloads: how many episodes are saved on this device and the space they use. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode downloaded} other{{count} episodes downloaded}}, using {size}.'**
  String sourceDownloadsUsage(int count, String size);

  /// Podcast settings > Downloads: button that deletes the podcast's downloaded episodes from this device.
  ///
  /// In en, this message translates to:
  /// **'Delete downloaded episodes'**
  String get sourceDeleteDownloads;

  /// Podcast settings > Downloads: asks before deleting the downloaded episodes. {size} is a size such as 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'Delete {count, plural, =1{the downloaded episode} other{all {count} downloaded episodes}} and free {size}? The podcast stays subscribed.'**
  String sourceDeleteDownloadsConfirm(int count, String size);

  /// Downloads screen: the space the downloads use and the space left on the device, above a bar. Sizes look like 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'{used} used · {free} free'**
  String downloadsStorage(String used, String free);

  /// Downloads screen: header of the downloaded podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get downloadsSectionPodcasts;

  /// Downloads screen: header of the downloaded songs.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get downloadsSectionMusic;

  /// Downloads screen: how many downloads a section or a podcast holds and the space they use. {size} looks like 12.4 MB.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}} · {size}'**
  String downloadsSectionSummary(int count, String size);

  /// Downloads screen: title while picking downloads to delete. {count} is how many are picked.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String downloadsSelected(int count);

  /// Downloads screen: picks every download.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get downloadsSelectAll;

  /// Downloads screen: picks the downloaded episodes that were listened to.
  ///
  /// In en, this message translates to:
  /// **'Select listened'**
  String get downloadsSelectListened;

  /// Downloads screen: button that deletes the picked downloads.
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get downloadsDeleteSelected;

  /// Downloads screen: how much of a downloaded episode was played.
  ///
  /// In en, this message translates to:
  /// **'{percent}% listened'**
  String downloadsListenedPercent(int percent);

  /// Downloads screen: a downloaded episode that was played to the end.
  ///
  /// In en, this message translates to:
  /// **'Listened'**
  String get downloadsListened;

  /// Preferences > Downloads (phone): the row that opens the downloads, with how many there are and the space they use.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing saved yet} =1{1 item, {size}} other{{count} items, {size}}}'**
  String downloadsManageSummary(int count, String size);

  /// Preferences > Downloads (phone): header of the group that holds the link to the downloads.
  ///
  /// In en, this message translates to:
  /// **'Saved offline'**
  String get downloadsGroupTitle;

  /// Preferences > Downloads (phone): the row that opens the list of downloaded songs and episodes.
  ///
  /// In en, this message translates to:
  /// **'Manage downloads'**
  String get downloadsManage;

  /// Label of where an item comes from (a local file, a Plex server, an RSS feed, a stream) in the File Info and Item Information windows.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get fileInfoSource;

  /// Title of the window or page that lists what is known of items that are not files on this device (tracks of a server, podcast episodes, streams).
  ///
  /// In en, this message translates to:
  /// **'Item information'**
  String get itemInfoTitle;

  /// Source of an item that is a file on this device, in the File Info and Item Information windows.
  ///
  /// In en, this message translates to:
  /// **'Local file'**
  String get itemInfoSourceLocal;

  /// Source of an item that is a web address added to the playlist rather than a file or a media source.
  ///
  /// In en, this message translates to:
  /// **'Internet stream'**
  String get itemInfoSourceStream;

  /// Source of a podcast episode that comes from an RSS feed.
  ///
  /// In en, this message translates to:
  /// **'RSS feed'**
  String get itemInfoSourceRss;

  /// Source of an item whose media source has since been removed.
  ///
  /// In en, this message translates to:
  /// **'Unknown source'**
  String get itemInfoSourceUnknown;

  /// Source of an item that comes from a media source, as the kind of source and the name the user gave it, for example Plex: Living room. {type} is the kind of source, {name} its name.
  ///
  /// In en, this message translates to:
  /// **'{type}: {name}'**
  String itemInfoSourceNamed(String type, String name);

  /// Tooltip of the button in the item information screen that goes to the previous of several items.
  ///
  /// In en, this message translates to:
  /// **'Previous item'**
  String get itemInfoPrevious;

  /// Tooltip of the button in the item information screen that goes to the next of several items.
  ///
  /// In en, this message translates to:
  /// **'Next item'**
  String get itemInfoNext;

  /// Shown under the pages of the item information screen when it describes several items: which one is on view.
  ///
  /// In en, this message translates to:
  /// **'{position} of {total}'**
  String itemInfoPosition(int position, int total);

  /// Tooltip of the button beside a value in the item information screen that copies the value to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get itemInfoCopy;

  /// Message shown after a value in the item information screen was copied to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'{label} copied'**
  String itemInfoCopied(String label);

  /// Label of the address of the server or feed that an item comes from, in the Item Information window.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get itemInfoServer;

  /// Context menu entry that opens the Item Information window for the selected items. {count} is how many items are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View item information...} other{View information for items...}}'**
  String viewItemInfo(int count);

  /// Context menu entry that opens the Item Information window for the selected podcast episodes. {count} is how many episodes are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View episode information...} other{View information for episodes...}}'**
  String viewEpisodeInfo(int count);

  /// Context menu entry that opens the information window for the podcast that was right-clicked.
  ///
  /// In en, this message translates to:
  /// **'View podcast information...'**
  String get viewPodcastInfo;

  /// Context menu entry that opens the information window for the audiobook that was right-clicked.
  ///
  /// In en, this message translates to:
  /// **'View audiobook information...'**
  String get viewBookInfo;

  /// Context menu entry that opens the Item Information window for the selected movies. {count} is how many movies are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View movie information...} other{View information for movies...}}'**
  String viewMovieInfo(int count);

  /// Context menu entry that opens the information window for the TV show that was right-clicked.
  ///
  /// In en, this message translates to:
  /// **'View show information...'**
  String get viewShowInfo;

  /// Label of how many episodes a podcast or TV show has, in the Item Information window.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get itemInfoEpisodes;

  /// Label of the description of a podcast, audiobook or TV show, in the Item Information window.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get itemInfoDescription;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
