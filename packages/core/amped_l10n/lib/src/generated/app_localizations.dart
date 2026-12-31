import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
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

  /// Title of the window that lists the skins of a bundle just added.
  ///
  /// In en, this message translates to:
  /// **'Skin pack'**
  String get skinBundleTitle;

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

  /// Full-screen visualizer control that jumps 15 seconds back.
  ///
  /// In en, this message translates to:
  /// **'Back 15 seconds'**
  String get videoBack15;

  /// Full-screen visualizer control that jumps 15 seconds forward.
  ///
  /// In en, this message translates to:
  /// **'Forward 15 seconds'**
  String get videoForward15;

  /// Full-screen visualizer control that shows the visualization before this one.
  ///
  /// In en, this message translates to:
  /// **'Previous visualization'**
  String get visPreviousVisualization;

  /// Full-screen visualizer control that shows the visualization after this one.
  ///
  /// In en, this message translates to:
  /// **'Next visualization'**
  String get visNextVisualization;

  /// Full-screen visualizer control that turns changing visualizations at random on or off.
  ///
  /// In en, this message translates to:
  /// **'Random visualizations'**
  String get visRandomVisualization;

  /// Shown over the visualization for a moment when playback starts or resumes.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get visStatusPlaying;

  /// Shown over the visualization for a moment when playback pauses.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get visStatusPaused;

  /// Shown over the visualization for a moment when playback stops.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get visStatusStopped;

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

  /// Submenu of the Window menu holding the studios.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get studioMenu;

  /// Menu entry that opens the skin studio, where skins and their Maki scripts are made. The trailing ellipsis marks that a window opens. Desktop only.
  ///
  /// In en, this message translates to:
  /// **'Skin Studio...'**
  String get skinStudioMenu;

  /// Title of the dialog that picks pictures to make a cursor from.
  ///
  /// In en, this message translates to:
  /// **'Import pictures'**
  String get skinStudioImportTitle;

  /// Name of the file type in the dialog that picks PNG and GIF files.
  ///
  /// In en, this message translates to:
  /// **'PNG and GIF pictures'**
  String get skinStudioImages;

  /// Title of the dialog that picks a cursor file.
  ///
  /// In en, this message translates to:
  /// **'Import cursor'**
  String get skinStudioImportCursorTitle;

  /// Name of the file type in the dialog that picks a cursor file.
  ///
  /// In en, this message translates to:
  /// **'Cursor files'**
  String get skinStudioCursorFiles;

  /// Title of the dialog that picks font files.
  ///
  /// In en, this message translates to:
  /// **'Add font'**
  String get skinStudioImportFontTitle;

  /// Name of the file type in the dialog that picks font files.
  ///
  /// In en, this message translates to:
  /// **'Font files'**
  String get skinStudioFontFiles;

  /// Title of the file dialog that picks a skin to open in the skin studio.
  ///
  /// In en, this message translates to:
  /// **'Open Skin'**
  String get skinStudioOpenTitle;

  /// Title of the file dialog that names a new skin project and picks where to keep it.
  ///
  /// In en, this message translates to:
  /// **'New Skin Project'**
  String get skinStudioNewTitle;

  /// Title of the file dialog that picks where the skin studio saves a skin.
  ///
  /// In en, this message translates to:
  /// **'Save Skin'**
  String get skinStudioSaveTitle;

  /// Title of the file dialog that picks where the skin studio exports a skin.
  ///
  /// In en, this message translates to:
  /// **'Export Skin'**
  String get skinStudioExportTitle;

  /// Name of the file type filter for skin archives in the skin studio's file dialogs.
  ///
  /// In en, this message translates to:
  /// **'Skin files'**
  String get skinStudioSkinFiles;

  /// Lower-case word added in parentheses to the name of a skin that is on only to be looked at from the skin studio, such as "My Skin (preview)".
  ///
  /// In en, this message translates to:
  /// **'preview'**
  String get skinStudioPreviewSuffix;

  /// Title of the skin studio window.
  ///
  /// In en, this message translates to:
  /// **'Skin Studio'**
  String get skinStudioWindowTitle;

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

  /// Message shown after a skin from the online browser is downloaded and made the active skin. {name} is the skin's name.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your skin'**
  String skinBrowserApplied(String name);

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

  /// Button that takes back the last change.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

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

  /// Submenu listing bookmarks, in the main menu and an item's menu.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarks;

  /// Bookmarks menu entry that bookmarks the current track.
  ///
  /// In en, this message translates to:
  /// **'Add current as bookmark'**
  String get bookmarkAddCurrent;

  /// Bookmarks menu entry that bookmarks the position playback is at.
  ///
  /// In en, this message translates to:
  /// **'Bookmark this position'**
  String get bookmarkPosition;

  /// Title of the dialog that renames a bookmark.
  ///
  /// In en, this message translates to:
  /// **'Rename bookmark'**
  String get bookmarkRenameTitle;

  /// Label of the field where a bookmark is renamed.
  ///
  /// In en, this message translates to:
  /// **'Bookmark name:'**
  String get bookmarkRenamePrompt;

  /// Title of the dialog that edits the note on a bookmark.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get bookmarkNoteTitle;

  /// Label of the field where the note on a bookmark is edited.
  ///
  /// In en, this message translates to:
  /// **'Note:'**
  String get bookmarkNotePrompt;

  /// Title of the dialog that creates a folder of bookmarks, and the name it offers.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get bookmarkNewFolderTitle;

  /// Title of the dialog that renames a folder of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get bookmarkRenameFolderTitle;

  /// Label of the field where a folder of bookmarks is named.
  ///
  /// In en, this message translates to:
  /// **'Folder name:'**
  String get bookmarkFolderPrompt;

  /// Bookmarks menu entry that shows the bookmarks in the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Edit bookmarks'**
  String get bookmarkEdit;

  /// Bookmarks menu entry that adds the bookmarks of a file.
  ///
  /// In en, this message translates to:
  /// **'Import bookmarks...'**
  String get bookmarkImport;

  /// Title of the dialog that picks a file of bookmarks to import.
  ///
  /// In en, this message translates to:
  /// **'Import bookmarks'**
  String get bookmarkImportTitle;

  /// Menu entry that writes bookmarks to a file: all of them, or those of the section or folder whose menu it is in.
  ///
  /// In en, this message translates to:
  /// **'Export bookmarks...'**
  String get bookmarkExport;

  /// Title of the dialog that asks where to save a file of bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Export bookmarks'**
  String get bookmarkExportTitle;

  /// The type of a file of bookmarks, in the open and save dialogs.
  ///
  /// In en, this message translates to:
  /// **'Bookmark files'**
  String get bookmarkFiles;

  /// Message after importing a file of bookmarks. {count} is how many it added; those that were there already are not counted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new bookmarks} =1{1 bookmark added} other{{count} bookmarks added}}'**
  String bookmarksImported(int count);

  /// Message when the file picked to import bookmarks from is none, is damaged or was made by a newer version.
  ///
  /// In en, this message translates to:
  /// **'This is not a bookmark file that Amped can read.'**
  String get bookmarkFileUnreadable;

  /// Message when a file of bookmarks could not be written.
  ///
  /// In en, this message translates to:
  /// **'The bookmarks could not be exported.'**
  String get bookmarkExportFailed;

  /// Playlist context-menu submenu for rating the selected items.
  ///
  /// In en, this message translates to:
  /// **'Rate items'**
  String get rateItems;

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

  /// Title of the dialog for adding media folders to the library.
  ///
  /// In en, this message translates to:
  /// **'Add media to Library'**
  String get mlAddMediaTitle;

  /// Title of the dialog for picking a folder to watch.
  ///
  /// In en, this message translates to:
  /// **'Watch folder'**
  String get watchFoldersAddTitle;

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

  /// Title of the window that shows a picture from the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get artworkTitle;

  /// Heading of the duration column in the Media Library's podcast view.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get mlColumnLength;

  /// Preferences switch: continue a podcast episode or audiobook where it was left off without asking.
  ///
  /// In en, this message translates to:
  /// **'Resume podcasts and audiobooks automatically'**
  String get autoResume;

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

  /// Preferences switch: fade a track out while the next one fades in.
  ///
  /// In en, this message translates to:
  /// **'Crossfade between tracks'**
  String get crossfade;

  /// Preferences switch: keep a track's pitch when its playback speed changes.
  ///
  /// In en, this message translates to:
  /// **'Keep the pitch when changing speed'**
  String get keepPitch;

  /// Preferences switch: show the real (wall-clock) seconds a track takes instead of the track's own seconds in the time displays.
  ///
  /// In en, this message translates to:
  /// **'Show real time instead of track time'**
  String get actualTime;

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

  /// Name of the source in the Media Library's source tree that holds the music added from this computer.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get mlSourceLocal;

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

  /// The name of a season of a TV show in a local folder that has no folder of its own.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String mlSeason(int number);

  /// Name of the source in the Media Library that lists the music, podcasts or audiobooks of all sources, shown when there is more than one source.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mlSourceAll;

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

  /// Name of the source in the Media Library's Videos section that lists the movies of all sources.
  ///
  /// In en, this message translates to:
  /// **'All movies'**
  String get mlSourceAllMovies;

  /// Name of the source in the Media Library's Videos section that lists the TV shows of all sources.
  ///
  /// In en, this message translates to:
  /// **'All TV shows'**
  String get mlSourceAllShows;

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

  /// Title of the dialog that searches for podcasts and subscribes to them.
  ///
  /// In en, this message translates to:
  /// **'Add a podcast'**
  String get podcastAddTitle;

  /// Media Library context menu entry that removes a podcast subscribed to on this device.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe'**
  String get mlMenuUnsubscribe;

  /// Media Library context menu entry that loads a remote source, or the tracks of one, from its server again.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get mlMenuRefreshSource;

  /// Question of the dialog that unsubscribes a server from a podcast.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe from {name}? This removes it from {server} for everyone who uses that server, along with their listening progress.'**
  String unsubscribeServerQuestion(String name, String server);

  /// Checkbox of the unsubscribe dialog: delete the episodes downloaded to this device.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Also remove the downloaded episode from this device ({size})} other{Also remove the {count} downloaded episodes from this device ({size})}}'**
  String unsubscribeRemoveDownloads(int count, String size);

  /// Checkbox of the unsubscribe dialog: have the server delete the podcast's files.
  ///
  /// In en, this message translates to:
  /// **'Also delete its episode files on the server'**
  String get unsubscribeDeleteFiles;

  /// Note under the checkbox for deleting the server's files.
  ///
  /// In en, this message translates to:
  /// **'If you keep the files, the server may add the podcast back when it next scans.'**
  String get unsubscribeKeptFilesNote;

  /// Shown in the unsubscribe dialog when the server refuses or can't be reached.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t unsubscribe. {reason}'**
  String unsubscribeFailed(String reason);

  /// Media Library context menu entry that loads a podcast's episodes from its server again.
  ///
  /// In en, this message translates to:
  /// **'Check for new episodes'**
  String get mlMenuRefreshPodcast;

  /// Media Library context menu entry that opens the rating submenu for the selected tracks. {count} is how many tracks are selected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Rate item} other{Rate items}}'**
  String mlMenuRate(int count);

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

  /// Title of the dialog that asks whether to clear the library.
  ///
  /// In en, this message translates to:
  /// **'Clear Library?'**
  String get mlClearLibraryConfirmTitle;

  /// The dialog that asks whether to clear the library: what clearing does, and that the files are not touched.
  ///
  /// In en, this message translates to:
  /// **'This removes every track from the library. The files stay on disk.'**
  String get mlClearLibraryConfirm;

  /// The clear-library dialog's second line, shown when the library watches folders: their tracks come back when the folders are scanned again.
  ///
  /// In en, this message translates to:
  /// **'Tracks in watched folders are added again when those folders are next scanned.'**
  String get mlClearLibraryConfirmWatchFolders;

  /// Menu entry that opens the Media Library preferences. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Media Library Preferences...'**
  String get mlPreferences;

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

  /// Title of the About dialog.
  ///
  /// In en, this message translates to:
  /// **'About Amped'**
  String get aboutAmpedTitle;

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
  /// **'Remove the preset \"{name}\"? Its file will be deleted.'**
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
  /// **'Visualizer presets (*.ampvis)'**
  String get visPresetFiles;

  /// Tagline shown under the app name in the About dialog.
  ///
  /// In en, this message translates to:
  /// **'Crank it up.'**
  String get ampedTagline;

  /// Version line in the About dialog: the app version and its build number.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({buildNumber})'**
  String aboutVersion(String version, String buildNumber);

  /// Label and tooltip of the button, in the About and update windows, that opens the developer's Buy Me a Coffee page in the browser.
  ///
  /// In en, this message translates to:
  /// **'Buy me a coffee'**
  String get buyMeACoffee;

  /// Button in the About window that lists the licenses of what Amped is built with.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get aboutLicenses;

  /// Button in the About dialog that opens a new issue on the issue tracker, with the log filled in.
  ///
  /// In en, this message translates to:
  /// **'Report a bug'**
  String get aboutReportBug;

  /// Shown in the About dialog after Report a bug, where the log went.
  ///
  /// In en, this message translates to:
  /// **'The issue page is open, with the latest log lines filled in. The log is on your clipboard: paste it into the report if it was cut short. Nothing is sent until you submit it there.'**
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

  /// Title of the file info dialog.
  ///
  /// In en, this message translates to:
  /// **'File Info'**
  String get fileInfoTitle;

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

  /// Label of a stream's address in the File Info box of phones and tablets.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get fileInfoAddress;

  /// Button that saves the artwork to an image file. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Save As...'**
  String get saveArtworkAs;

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

  /// Error shown when a chosen file isn't a skin. {name} is the file name.
  ///
  /// In en, this message translates to:
  /// **'{name} is not a skin.'**
  String skinNotValid(String name);

  /// Error shown when a picked skin fails to load. {name} is the skin's name.
  ///
  /// In en, this message translates to:
  /// **'{name} could not be loaded, so the skin was not changed. Please report a bug so it can be fixed.'**
  String skinLoadFailed(String name);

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

  /// Prompt above the fields of the network share sign-in window when an item of a media source is played and the server refuses the source's saved login.
  ///
  /// In en, this message translates to:
  /// **'The media source “{source}” needs you to sign in. Enter the name and password for {server}:'**
  String remoteLoginSourcePrompt(String source, String server);

  /// Warning in the network share sign-in window and in the setup of a WebDAV source, when the server's address does not use HTTPS.
  ///
  /// In en, this message translates to:
  /// **'With HTTPS off, the password is sent unencrypted.'**
  String get shareUnencrypted;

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

  /// Shown in the song title while a track that is not on this machine loads before it plays, when no progress of it is known.
  ///
  /// In en, this message translates to:
  /// **'Buffering...'**
  String get buffering;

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

  /// Preferences > Remote sources: a kind of source.
  ///
  /// In en, this message translates to:
  /// **'Navidrome / Subsonic'**
  String get libraryTypeNavidrome;

  /// A kind of source: a folder on a Samba (Windows file sharing) server
  ///
  /// In en, this message translates to:
  /// **'Samba share'**
  String get libraryTypeSamba;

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

  /// What a Samba share source brings
  ///
  /// In en, this message translates to:
  /// **'A folder on a NAS or a Windows computer'**
  String get libraryDescribeSamba;

  /// What a WebDAV source brings
  ///
  /// In en, this message translates to:
  /// **'A folder on a WebDAV server, such as Nextcloud'**
  String get libraryDescribeWebDav;

  /// Preferences > Remote sources: what a kind of source is.
  ///
  /// In en, this message translates to:
  /// **'Podcasts and audiobooks from your server'**
  String get libraryDescribeAudiobookshelf;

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

  /// Title of the window shown when the last run ended without saving the playlist.
  ///
  /// In en, this message translates to:
  /// **'Recover playlist?'**
  String get recoverPlaylistTitle;

  /// Asks whether to bring back playlist changes that were lost in a crash.
  ///
  /// In en, this message translates to:
  /// **'Amped did not save your playlist last time. Recover the changes?'**
  String get recoverPlaylistMessage;

  /// Button that brings back the unsaved playlist changes.
  ///
  /// In en, this message translates to:
  /// **'Recover'**
  String get recoverPlaylistRecover;

  /// Button that drops the unsaved playlist changes.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get recoverPlaylistDiscard;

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
  /// **'{count, plural, =1{1 file wasn\'t added: its format doesn\'t play on phones and tablets.} other{{count} files weren\'t added: their formats don\'t play on phones and tablets.}}'**
  String mobileUnsupportedFiles(int count);

  /// Phone and tablet app: shown when a picked video folder could not be added.
  ///
  /// In en, this message translates to:
  /// **'That folder couldn\'t be added.'**
  String get mobileFolderNotAdded;

  /// Phone and tablet app: full-screen video control that returns to the video window.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get mobileExitFullScreen;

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

  /// Phone and tablet app: tooltip of a library track's button.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get mobileAddToPlaylist;

  /// Phone and tablet app: menu item of a server's playlist that keeps its tracks as a saved playlist.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get mobileSaveCopy;

  /// Phone and tablet app: message when a server's playlist can't be read.
  ///
  /// In en, this message translates to:
  /// **'Could not read the playlist'**
  String get mobilePlaylistUnread;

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

  /// Android: name, in the system settings, of the channel of the notification that says a network share needs the user to sign in.
  ///
  /// In en, this message translates to:
  /// **'Sign-in needed'**
  String get mobileSignInChannel;

  /// Notification on a phone in the background: playback stopped because a network share no longer accepts the saved login. Tapping it opens the app, which asks for the login.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {source} to keep playing'**
  String mobileSignInNotice(String source);

  /// Phone and tablet app: message at the bottom while the login of a network share is tried on its server, after playback stopped for it in the background.
  ///
  /// In en, this message translates to:
  /// **'Checking the sign-in to {source}…'**
  String mobileSignInChecking(String source);

  /// Phone and tablet app: message when the app was opened to sign in to a network share whose server can't be reached. Play asks for the login again.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {source}. Press Play to try again.'**
  String mobileSignInUnreachable(String source);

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
  /// **'Music and videos in a folder, kept up to date as it changes'**
  String get mobileFolderSourceHint;

  /// Phone and tablet app: kind of source that is a folder of videos.
  ///
  /// In en, this message translates to:
  /// **'Video folder'**
  String get mobileVideoFolder;

  /// Phone and tablet app: what a video folder source brings.
  ///
  /// In en, this message translates to:
  /// **'Videos in a folder you choose, played where they are'**
  String get mobileVideoFolderHint;

  /// Phone and tablet app: row in the list of video folders that opens the folder picker.
  ///
  /// In en, this message translates to:
  /// **'Add video folder...'**
  String get mobileAddVideoFolderRow;

  /// Phone and tablet app: shown for a video folder with nothing in it.
  ///
  /// In en, this message translates to:
  /// **'There\'s no video Amped can play in that folder.'**
  String get mobileNoVideosInFolder;

  /// Phone and tablet app: shown for a video folder that can't be read.
  ///
  /// In en, this message translates to:
  /// **'This folder can\'t be reached right now.'**
  String get mobileVideoFolderUnreachable;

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

  /// Phone and tablet app: shown when access to the phone's media was refused.
  ///
  /// In en, this message translates to:
  /// **'Amped needs permission to read your music and videos.'**
  String get mobileNeedsAccess;

  /// macOS app: shown in the song title when a Speex track is skipped because it can't be decoded there.
  ///
  /// In en, this message translates to:
  /// **'macOS can\'t play Speex files.'**
  String get macSpeexUnsupported;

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

  /// Phone and tablet app: what the Media Library window's close button does, for screen readers.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get mlTouchClose;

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

  /// Android app: main menu entry that lists the devices to cast what is playing to.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get mobileCast;

  /// iPhone and iPad app: what a screen reader calls the dimmed screen with the cover, shown during a cast; tapping it brings the app back.
  ///
  /// In en, this message translates to:
  /// **'Show Amped'**
  String get mobileCastDimmed;

  /// iPhone and iPad app: message shown when the system's list of AirPlay speakers didn't open. AirPlay is Apple's name and is not translated.
  ///
  /// In en, this message translates to:
  /// **'AirPlay isn\'t available on this device.'**
  String get mobileAirPlayUnavailable;

  /// iPhone and iPad app: main menu entry that opens the system's list of AirPlay speakers. AirPlay is Apple's name and is not translated.
  ///
  /// In en, this message translates to:
  /// **'AirPlay'**
  String get mobileAirPlay;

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

  /// Heading above the list of sources on the Media Sources page.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get librarySourcesSection;

  /// Explains the Media Library preferences page.
  ///
  /// In en, this message translates to:
  /// **'How the Media Library sorts and filters. It remembers what you pick there, and what you pick here changes it too.'**
  String get mediaLibraryPrefsHint;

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

  /// Why subscribing a podcast to a remote source failed: the server has no podcast library.
  ///
  /// In en, this message translates to:
  /// **'The server has no library for podcasts.'**
  String get sourceNoPodcastLibrary;

  /// Why subscribing a podcast failed: the source's server does not offer it.
  ///
  /// In en, this message translates to:
  /// **'That source can\'t subscribe to podcasts.'**
  String get sourceCannotSubscribe;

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

  /// Why a source failed or was not saved: the system's store of passwords, such as the keychain or keyring, is locked or missing.
  ///
  /// In en, this message translates to:
  /// **'Amped can\'t use the system\'s password storage. Unlock it and try again.'**
  String get sourcePasswordStoreUnavailable;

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

  /// Why a picture can't be written to an MP4 file.
  ///
  /// In en, this message translates to:
  /// **'The file can\'t hold this image type. Use a JPEG or PNG image'**
  String get tagProblemUnsupportedPictureType;

  /// Why a picture can't be written to a damaged or unusual MP4 file.
  ///
  /// In en, this message translates to:
  /// **'This MP4 file can\'t be rewritten safely, so it was left unchanged'**
  String get tagProblemUnsafeMp4Layout;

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

  /// Line under the Audio page title.
  ///
  /// In en, this message translates to:
  /// **'How music and other audio start, fade and play back.'**
  String get audioPreferencesHint;

  /// Tooltip of the section header on the phone's Preferences, which opens a menu of the sections to jump to.
  ///
  /// In en, this message translates to:
  /// **'Jump to a section'**
  String get mobilePreferencesJumpTo;

  /// One line under Audio in the phone Preferences section menu.
  ///
  /// In en, this message translates to:
  /// **'Resuming, crossfade and time display'**
  String get mobilePreferencesAudioSummary;

  /// One line under Media Library in the phone Preferences section menu.
  ///
  /// In en, this message translates to:
  /// **'Media sources, sorting and filtering'**
  String get mobilePreferencesLibrarySummary;

  /// Media Library context menu entry that saves the selected remote items for offline listening. {count} is how many items will be downloaded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Download} other{Download {count} items}}'**
  String mlMenuDownload(int count);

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

  /// Preferences > Downloads: a line under the page's header, and the subtitle of the link to the downloads on a phone.
  ///
  /// In en, this message translates to:
  /// **'Songs and episodes saved on this device for offline listening.'**
  String get downloadsHint;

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

  /// Said in the studio when a picked or dropped file is no skin.
  ///
  /// In en, this message translates to:
  /// **'Could not open {name} as a skin.'**
  String skinStudioOpenFailed(String name);

  /// Name of the file type of a skin studio project in a save dialog.
  ///
  /// In en, this message translates to:
  /// **'Skin studio projects'**
  String get skinStudioProjectFiles;

  /// Said after tracks were added to a playlist a server keeps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 track to {name}} other{Added {count} tracks to {name}}}'**
  String serverPlaylistAdded(int count, String name);

  /// Said when none of the dropped tracks are on the playlist's server.
  ///
  /// In en, this message translates to:
  /// **'Nothing added to {name}: its server does not have these tracks'**
  String serverPlaylistNothingAdded(String name);

  /// Said when the server did not take the tracks.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add to {name}: {reason}'**
  String serverPlaylistAddFailed(String name, String reason);

  /// Preferences, General: the heading over settings about skin files.
  ///
  /// In en, this message translates to:
  /// **'Skin files'**
  String get skinFilesGroup;

  /// Preferences, General: whether the file manager shows each skin file as a picture of the skin.
  ///
  /// In en, this message translates to:
  /// **'Show skins as their icons'**
  String get skinIconsLabel;

  /// Preferences, General: under the switch for picture icons of skin files.
  ///
  /// In en, this message translates to:
  /// **'Your file manager may keep the old icons until you restart it.'**
  String get skinIconsHint;

  /// Preferences, General: the heading for the settings of the home screen widgets.
  ///
  /// In en, this message translates to:
  /// **'Home widgets'**
  String get homeWidgetGroup;

  /// Preferences, General: which colors the home screen widgets use.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get homeWidgetStyle;

  /// A home widget style: the app's own colors.
  ///
  /// In en, this message translates to:
  /// **'Amped theme'**
  String get homeWidgetStyleAmped;

  /// Under the Amped theme home widget style.
  ///
  /// In en, this message translates to:
  /// **'Accent from the current skin, or Amped\'s own theme'**
  String get homeWidgetStyleAmpedHint;

  /// The home widget style drawn with the current skin's pictures.
  ///
  /// In en, this message translates to:
  /// **'Skin'**
  String get homeWidgetStyleSkin;

  /// What the Skin home widget style looks like.
  ///
  /// In en, this message translates to:
  /// **'Album art in the current skin\'s window frame'**
  String get homeWidgetStyleSkinHint;

  /// A home widget style: the device's colors.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get homeWidgetStyleSystem;

  /// Under the System home widget style.
  ///
  /// In en, this message translates to:
  /// **'Your device\'s accent color'**
  String get homeWidgetStyleSystemHint;

  /// Heading of the question before a backup replaces the current setup.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get restoreWarningTitle;

  /// Under that heading: what a restore replaces and removes.
  ///
  /// In en, this message translates to:
  /// **'Your settings, playlists, library records, skins and presets will be replaced. Anything added since this backup will be removed, though skins stay unless the backup holds all of them.'**
  String get restoreWarningBody;

  /// Under that heading: when the restore happens, and that servers need signing in to again.
  ///
  /// In en, this message translates to:
  /// **'Amped restores it the next time it opens. You\'ll need to sign in to your servers again.'**
  String get restoreWarningNext;

  /// Under that heading: when and where the backup was made.
  ///
  /// In en, this message translates to:
  /// **'Backup from {date}, {time} · Amped {version} on {platform}'**
  String restoreWarningDetails(
    DateTime date,
    DateTime time,
    String version,
    String platform,
  );

  /// The button that goes ahead with a restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreAction;

  /// Heading once a restore waits for Amped to be opened again.
  ///
  /// In en, this message translates to:
  /// **'Restart to finish restoring'**
  String get restoreRestartTitle;

  /// Heading when a backup could not be restored.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t restore'**
  String get restoreFailedTitle;

  /// Heading when a backup could not be made.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t back up'**
  String get backupSaveFailedTitle;

  /// Button that puts off quitting to finish a restore.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get restoreLater;

  /// Button that quits Amped to finish a restore.
  ///
  /// In en, this message translates to:
  /// **'Quit Amped'**
  String get restoreQuit;

  /// How to finish a restore where Amped can quit itself.
  ///
  /// In en, this message translates to:
  /// **'Quit Amped and open it again to finish restoring. Changes you make before then will be replaced.'**
  String get restoreRestartDesktop;

  /// How to finish a restore where Amped can't quit itself.
  ///
  /// In en, this message translates to:
  /// **'Close Amped and open it again to finish restoring. Changes you make before then will be replaced.'**
  String get restoreRestartMobile;

  /// Heading once a backup has been restored.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get restoreDone;

  /// After a restore: passwords aren't in a backup.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your servers again.'**
  String get restoreSignIn;

  /// Above the folders that restored entries are missing from.
  ///
  /// In en, this message translates to:
  /// **'These locations were not found:'**
  String get restoreMissingPaths;

  /// Above the video folders that may need to be added again.
  ///
  /// In en, this message translates to:
  /// **'Add these video folders again if they are missing:'**
  String get restoreVideoFolders;

  /// A restore failed and nothing changed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be restored. Your previous setup is unchanged.'**
  String get restoreRolledBack;

  /// A restore failed and left the setup half changed; the copy's folder follows.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be restored, and parts of your previous setup could not be put back. A copy of it is in this folder:'**
  String get restoreNotPutBack;

  /// A setup or a backup over the size limit.
  ///
  /// In en, this message translates to:
  /// **'It is larger than the 512 MB Amped can restore.'**
  String get backupTooLarge;

  /// Title of the backup and restore dialogs.
  ///
  /// In en, this message translates to:
  /// **'Backup and restore'**
  String get backupTitle;

  /// The chosen file is not a backup Amped can read.
  ///
  /// In en, this message translates to:
  /// **'This file is not a usable Amped backup.'**
  String get backupDamaged;

  /// The backup is from a later release.
  ///
  /// In en, this message translates to:
  /// **'This backup is from a newer version of Amped. Update Amped to restore it.'**
  String get backupNewer;

  /// A backup file could not be written.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be saved.'**
  String get backupFailed;

  /// Title of the save dialog for a backup.
  ///
  /// In en, this message translates to:
  /// **'Back up settings'**
  String get backupSaveTitle;

  /// Title of the file picker for a backup.
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get backupOpenTitle;

  /// Name of the .ampcfg file type in file dialogs.
  ///
  /// In en, this message translates to:
  /// **'Amped backup'**
  String get backupFileType;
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
