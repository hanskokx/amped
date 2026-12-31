import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'remote_sources_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RemoteSourcesLocalizations
/// returned by `RemoteSourcesLocalizations.of(context)`.
///
/// Applications need to include `RemoteSourcesLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/remote_sources_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RemoteSourcesLocalizations.localizationsDelegates,
///   supportedLocales: RemoteSourcesLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RemoteSourcesLocalizations.supportedLocales
/// property.
abstract class RemoteSourcesLocalizations {
  RemoteSourcesLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RemoteSourcesLocalizations of(BuildContext context) {
    return Localizations.of<RemoteSourcesLocalizations>(
      context,
      RemoteSourcesLocalizations,
    )!;
  }

  static const LocalizationsDelegate<RemoteSourcesLocalizations> delegate =
      _RemoteSourcesLocalizationsDelegate();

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

  /// Preferences > Remote sources: heading of the list of kinds of source.
  ///
  /// In en, this message translates to:
  /// **'Choose what to add'**
  String get libraryChooseSourceType;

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

  /// Add podcast dialog: shown under the emblem before the first search, so the empty dialog is an invitation.
  ///
  /// In en, this message translates to:
  /// **'Find a podcast to subscribe to.'**
  String get addPodcastEmptyPrompt;

  /// Preferences > Remote sources: shown between the podcast search and the address field.
  ///
  /// In en, this message translates to:
  /// **'Or enter the feed address yourself:'**
  String get libraryPodcastOrFeed;

  /// Add podcast dialog: button of a search result that subscribes to that podcast.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get addPodcastSubscribe;

  /// Add podcast dialog: shown on a search result once it was subscribed to.
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get addPodcastSubscribed;

  /// Preferences > Remote sources: title of the dialog that asks whether a new podcast is added to this device or to a connected server.
  ///
  /// In en, this message translates to:
  /// **'Where should this podcast go?'**
  String get libraryPodcastWhereTitle;

  /// Preferences > Remote sources: description of the "this device" choice in the dialog that asks where a new podcast goes.
  ///
  /// In en, this message translates to:
  /// **'Amped keeps the episodes on this device.'**
  String get libraryPodcastLocal;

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

  /// Title of the dialog that asks what a local folder holds.
  ///
  /// In en, this message translates to:
  /// **'What\'s in this folder?'**
  String get libraryFolderKindTitle;

  /// Label of the setting that says what a local folder holds.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get libraryFolderKind;

  /// A kind of folder: music and videos together.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get libraryFolderKindMixed;

  /// A kind of folder.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get libraryFolderKindMusic;

  /// A kind of folder.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get libraryFolderKindMovies;

  /// A kind of folder.
  ///
  /// In en, this message translates to:
  /// **'TV shows'**
  String get libraryFolderKindShows;

  /// A kind of folder: video files, listed as plain videos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get libraryFolderKindVideos;

  /// A kind of folder.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get libraryFolderKindAudiobooks;

  /// A kind of folder.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get libraryFolderKindPodcasts;

  /// A kind of source to add: a folder on this device.
  ///
  /// In en, this message translates to:
  /// **'Local Folder'**
  String get libraryLocalFolder;

  /// Explains the Local Folder kind of source.
  ///
  /// In en, this message translates to:
  /// **'Music, videos, audiobooks or podcasts in a folder on this device. They are added to the Media Library, and removed from it again when they are deleted.'**
  String get libraryLocalFolderHint;

  /// Asks to confirm removing a local folder; {name} is the folder.
  ///
  /// In en, this message translates to:
  /// **'Stop watching {name}? Its files stay where they are, but leave the Media Library.'**
  String libraryRemoveFolderConfirm(String name);

  /// Line under the Media Sources page title.
  ///
  /// In en, this message translates to:
  /// **'The folders and servers Amped plays your media from. They appear in your Media Library.'**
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

  /// Preferences > Remote sources > podcast: choice of how many episodes to keep.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Newest episode} other{Newest {count} episodes}}'**
  String sourceKeepEpisodesCount(int count);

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

  /// Heading over the box showing the device's storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get downloadsStorageHeading;

  /// Downloads screen: heading above the storage bar. Sizes look like 12.4 GB.
  ///
  /// In en, this message translates to:
  /// **'{free} free of {total}'**
  String downloadsStorageTitle(String free, String total);

  /// Downloads screen: the storage bar's part taken by everything but Amped's downloads.
  ///
  /// In en, this message translates to:
  /// **'Other apps and system'**
  String get downloadsStorageOther;

  /// Downloads screen: the storage bar's unused part.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get downloadsStorageFree;

  /// Downloads screen: one entry of the storage bar's legend, such as "Music · 12.4 MB".
  ///
  /// In en, this message translates to:
  /// **'{label} · {size}'**
  String downloadsStorageEntry(String label, String size);

  /// Downloads screen: heading of the settings for every download.
  ///
  /// In en, this message translates to:
  /// **'All downloads'**
  String get downloadsAll;

  /// Downloads screen: switch holding downloads on a mobile network.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get downloadsWifiOnly;

  /// Downloads screen: explains the Wi-Fi only switch.
  ///
  /// In en, this message translates to:
  /// **'Downloads wait while you\'re on a mobile network.'**
  String get downloadsWifiOnlyHint;

  /// Downloads screen: how much downloads may take.
  ///
  /// In en, this message translates to:
  /// **'Storage limit'**
  String get downloadsLimit;

  /// Downloads screen: explains the storage limit.
  ///
  /// In en, this message translates to:
  /// **'Automatic downloads wait once downloads take this much.'**
  String get downloadsLimitHint;

  /// Downloads screen: the storage limit's choice of none.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get downloadsNoLimit;

  /// Downloads screen: heading of what a new subscription starts with.
  ///
  /// In en, this message translates to:
  /// **'New podcasts'**
  String get downloadsNewPodcasts;

  /// Downloads screen: explains the New podcasts heading.
  ///
  /// In en, this message translates to:
  /// **'What a podcast you subscribe to starts with. Change one you have in Media Sources.'**
  String get downloadsNewPodcastsHint;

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

  /// Preferences > Remote sources: button that opens the list of kinds of source that can be added.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get libraryAddSource;

  /// Preferences > Remote sources: asks before removing a source.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}? Its saved sign-in is forgotten.'**
  String libraryRemoveConfirm(String name);

  /// Preferences > Remote sources > Samba or WebDAV setup: which step is shown.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 4: {name}'**
  String shareStep(int step, String name);

  /// Preferences > Remote sources > Samba or WebDAV setup: name of the first step.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get shareStepServer;

  /// Preferences > Remote sources > Samba or WebDAV setup: name of the second step.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get shareStepSignIn;

  /// Preferences > Remote sources > Samba or WebDAV setup: name of the third step.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get shareStepFolder;

  /// Preferences > Remote sources > Samba or WebDAV setup: name of the last step.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get shareStepFinish;

  /// Preferences > Remote sources > Samba or WebDAV setup: button that tests this step and goes to the next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get shareNext;

  /// Preferences > Remote sources > Samba or WebDAV setup: what to type on the server step, Samba.
  ///
  /// In en, this message translates to:
  /// **'The name or IP address of the NAS or computer, such as nas.local. You can also paste an smb:// address.'**
  String get shareServerHintSamba;

  /// Preferences > Remote sources > Samba or WebDAV setup: what to type on the server step, WebDAV.
  ///
  /// In en, this message translates to:
  /// **'The address from the server\'s WebDAV settings. You can also paste a full https:// URL.'**
  String get shareServerHintWebdav;

  /// Preferences > Remote sources > Samba or WebDAV setup: button that adds the folder in the path field.
  ///
  /// In en, this message translates to:
  /// **'Use this folder'**
  String get shareUseFolder;

  /// Preferences > Remote sources > Samba or WebDAV setup: button that adds the source.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get shareAdd;

  /// Preferences > Remote sources > Samba or WebDAV setup: switch for an encrypted WebDAV connection.
  ///
  /// In en, this message translates to:
  /// **'Use HTTPS (encrypted)'**
  String get shareHttps;

  /// Preferences > Remote sources > Samba or WebDAV setup: label of the WebDAV port field.
  ///
  /// In en, this message translates to:
  /// **'Port (optional)'**
  String get sharePort;

  /// Preferences > Remote sources > Samba or WebDAV setup: switch for signing in without a name.
  ///
  /// In en, this message translates to:
  /// **'Sign in as a guest'**
  String get shareGuest;

  /// Preferences > Remote sources > Samba or WebDAV setup: label of the Windows domain field.
  ///
  /// In en, this message translates to:
  /// **'Domain (optional)'**
  String get shareDomain;

  /// Preferences > Remote sources > Samba or WebDAV setup: label of the protocol version choice.
  ///
  /// In en, this message translates to:
  /// **'SMB version'**
  String get shareSmbVersion;

  /// Preferences > Remote sources > Samba or WebDAV setup: protocol version choice.
  ///
  /// In en, this message translates to:
  /// **'Automatic (SMB 1 to 2.1)'**
  String get shareSmbAutomatic;

  /// Preferences > Remote sources > Samba or WebDAV setup: protocol version choice.
  ///
  /// In en, this message translates to:
  /// **'SMB 1 only'**
  String get shareSmb1;

  /// Preferences > Remote sources > Samba or WebDAV setup: line under the SMB version field.
  ///
  /// In en, this message translates to:
  /// **'Amped speaks SMB 1 to 2.1. Servers that only allow SMB 3 cannot be used.'**
  String get shareSmbVersionHelp;

  /// Preferences > Remote sources > Samba or WebDAV setup: why the password must be typed again while editing.
  ///
  /// In en, this message translates to:
  /// **'The server, port or encryption changed, so type the password again. Amped only sends a saved password to the server it was saved for.'**
  String get sharePasswordNeeded;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The saved password could not be read. Type it again.'**
  String get sharePasswordUnreadable;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'Type the server\'s name or address.'**
  String get shareNoHost;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The port is a number from 1 to 65535.'**
  String get shareInvalidPort;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'Type a username, or sign in as a guest.'**
  String get shareNoUser;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'Type the name of a share.'**
  String get shareNoShare;

  /// Preferences > Remote sources > Samba or WebDAV setup: label of the field that holds the chosen folder's path.
  ///
  /// In en, this message translates to:
  /// **'Folder path'**
  String get shareFolderPath;

  /// Preferences > Remote sources > Samba or WebDAV setup: explains the folder step.
  ///
  /// In en, this message translates to:
  /// **'Open the folder to add, or type its path.'**
  String get shareFolderHint;

  /// Preferences > Remote sources > Samba or WebDAV setup: button.
  ///
  /// In en, this message translates to:
  /// **'Up one folder'**
  String get shareFolderUp;

  /// Preferences > Remote sources > Samba or WebDAV setup: the server and folder about to be added.
  ///
  /// In en, this message translates to:
  /// **'{server} / {folder}'**
  String shareTarget(String server, String folder);

  /// Preferences > Remote sources > Samba or WebDAV setup: shown instead of the list of shares.
  ///
  /// In en, this message translates to:
  /// **'This server does not list its shares. Type the share and folder, such as Media/Music.'**
  String get shareNoList;

  /// Preferences > Remote sources > Samba or WebDAV setup: an empty folder list.
  ///
  /// In en, this message translates to:
  /// **'No folders inside this one.'**
  String get shareNoFolders;

  /// Preferences > Remote sources > Samba or WebDAV setup: shown while the server is tested.
  ///
  /// In en, this message translates to:
  /// **'Looking for {host}...'**
  String shareReaching(String host);

  /// Preferences > Remote sources > Samba or WebDAV setup: shown while the login is tested.
  ///
  /// In en, this message translates to:
  /// **'Signing in...'**
  String get shareSigningIn;

  /// Preferences > Remote sources > Samba or WebDAV setup: shown while a folder is listed.
  ///
  /// In en, this message translates to:
  /// **'Reading the folder...'**
  String get shareReading;

  /// Preferences > Remote sources > Samba or WebDAV setup: shown while the folder is searched.
  ///
  /// In en, this message translates to:
  /// **'Looking for something to play...'**
  String get shareSearching;

  /// Preferences > Remote sources > Samba or WebDAV setup: result of the last test.
  ///
  /// In en, this message translates to:
  /// **'Found something to play.'**
  String get shareFound;

  /// Preferences > Remote sources > Samba or WebDAV setup: warning.
  ///
  /// In en, this message translates to:
  /// **'Nothing playable was found here. You can still use this folder.'**
  String get shareNothing;

  /// Preferences > Remote sources > Samba or WebDAV setup: warning.
  ///
  /// In en, this message translates to:
  /// **'Could not check the folder for something to play. You can still use it.'**
  String get shareUnchecked;

  /// Preferences > Remote sources > Samba or WebDAV setup: button that searches the folder again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get shareRetry;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The server was not found. Check the name, and that the server is on.'**
  String get shareProblemHostNotFound;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'Nothing answers at that address and port. Check that the server is on and file sharing is turned on.'**
  String get shareProblemUnreachable;

  /// Preferences > Remote sources > Samba or WebDAV setup: no Samba server answers.
  ///
  /// In en, this message translates to:
  /// **'Nothing answers at that address. Check that the server is on and file sharing is turned on.'**
  String get shareProblemUnreachableSamba;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer. Check that it is on and can be reached from this device.'**
  String get shareProblemTimedOut;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The server\'s certificate is not accepted.'**
  String get shareProblemCertificate;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The username or password was refused.'**
  String get shareProblemLogin;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'The server does not let guests in.'**
  String get shareProblemGuest;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'Could not agree on an SMB version. Amped speaks SMB 1 to 2.1, so a server that only allows SMB 3 cannot be used.'**
  String get shareProblemVersion;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'There is no such folder.'**
  String get shareProblemNoFolder;

  /// Preferences > Remote sources > Samba or WebDAV setup: error.
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to read this folder.'**
  String get shareProblemForbidden;

  /// Preferences > Remote sources > Samba or WebDAV setup: error whose cause is in the line below.
  ///
  /// In en, this message translates to:
  /// **'That did not work.'**
  String get shareProblemOther;

  /// Heading over the kinds of source on this device.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get libraryOnThisDevice;

  /// Heading over the media server kinds of source.
  ///
  /// In en, this message translates to:
  /// **'Media servers'**
  String get libraryMediaServers;

  /// Heading over the network folder kinds of source.
  ///
  /// In en, this message translates to:
  /// **'Network folders'**
  String get libraryNetworkFolders;

  /// Heading over the online kinds of source.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get libraryOnlineSources;

  /// Line under Local Folder in the list of kinds to add.
  ///
  /// In en, this message translates to:
  /// **'Music, videos, audiobooks or podcasts'**
  String get libraryLocalFolderRowHint;
}

class _RemoteSourcesLocalizationsDelegate
    extends LocalizationsDelegate<RemoteSourcesLocalizations> {
  const _RemoteSourcesLocalizationsDelegate();

  @override
  Future<RemoteSourcesLocalizations> load(Locale locale) {
    return SynchronousFuture<RemoteSourcesLocalizations>(
      lookupRemoteSourcesLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_RemoteSourcesLocalizationsDelegate old) => false;
}

RemoteSourcesLocalizations lookupRemoteSourcesLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return RemoteSourcesLocalizationsEn();
  }

  throw FlutterError(
    'RemoteSourcesLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
