// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'remote_sources_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RemoteSourcesLocalizationsEn extends RemoteSourcesLocalizations {
  RemoteSourcesLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get sourceRefreshSettingsTitle => 'Refresh settings';

  @override
  String get sourcePlaybackSettingsTitle => 'Playback';

  @override
  String get sourceRefreshGroupStartup => 'Startup';

  @override
  String get sourceRefreshGroupBackground => 'Background';

  @override
  String get sourceRefreshGroupInApp => 'In-app';

  @override
  String get sourceRefreshNewEpisodes => ' New episodes are announced.';

  @override
  String get sourceRefreshAtStartup => 'Refresh at startup';

  @override
  String get sourceRefreshAtStartupHint =>
      'Looks at the source once each time Amped starts.';

  @override
  String get sourceRefreshInBackground =>
      'Refresh automatically in the background';

  @override
  String get sourceRefreshBackgroundMobileHint =>
      'Looks at the source even when Amped isn\'t open, about every 15 minutes unless you chose another interval. The system picks the exact time, so it can be later.';

  @override
  String get sourceRefreshWhileRunning => 'Refresh while Amped is running';

  @override
  String get sourceRefreshWhileRunningHint =>
      'Looks at the source again at the chosen interval.';

  @override
  String get sourceRefreshEvery => 'Refresh every';

  @override
  String get sourceRefreshFirst => 'First refresh after starting';

  @override
  String get sourceCompletedMode => 'Count as played';

  @override
  String get sourceCompletedPercentLabel => 'Percentage played';

  @override
  String get sourceCompletedRemainingLabel => 'Time left';

  @override
  String get sourceCopy => 'Copy';

  @override
  String get sourceCopied => 'Copied';

  @override
  String get sourcePasswordShow => 'Show';

  @override
  String get sourcePasswordHide => 'Hide';

  @override
  String get sourceCompletedPercent => 'From a percentage played';

  @override
  String get sourceCompletedRemaining => 'When this much is left';

  @override
  String get sourceCompletedHint =>
      'Played episodes are left out of the number of new episodes, and are not offered for resuming.';

  @override
  String percentValue(int percent) {
    return '$percent%';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String durationSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String get libraryChooseSourceType => 'Choose what to add';

  @override
  String get libraryRemoteSources => 'Remote sources';

  @override
  String get libraryRemoteSourcesHint =>
      'Music, videos, podcasts and audiobooks from your servers and online accounts. They appear in the Media Library.';

  @override
  String libraryAddSourceTitle(String type) {
    return 'Add $type';
  }

  @override
  String libraryEditSourceTitle(String name) {
    return 'Edit $name';
  }

  @override
  String get libraryBack => 'Back';

  @override
  String get librarySourceLoading => 'Loading...';

  @override
  String get librarySourceConnect => 'Connect';

  @override
  String get librarySourceSubscribe => 'Subscribe';

  @override
  String get librarySourceNameOptional => 'Name (optional)';

  @override
  String get libraryPodcastSearchHint => 'Podcast name or topic';

  @override
  String get libraryPodcastNoResults => 'No podcasts found.';

  @override
  String get addPodcastEmptyPrompt => 'Find a podcast to subscribe to.';

  @override
  String get libraryPodcastOrFeed => 'Or enter the feed address yourself:';

  @override
  String get addPodcastSubscribe => 'Subscribe';

  @override
  String get addPodcastSubscribed => 'Subscribed';

  @override
  String get libraryPodcastWhereTitle => 'Where should this podcast go?';

  @override
  String get libraryPodcastLocal => 'Amped keeps the episodes on this device.';

  @override
  String get libraryPlexSignedIn =>
      'Signed in to Plex. Check the server address, then connect.';

  @override
  String get libraryPlexOrToken =>
      'Or enter the server address and token yourself:';

  @override
  String get librarySourceUser => 'Username';

  @override
  String get librarySourceFeedUrl => 'RSS feed URL';

  @override
  String get librarySourceApiToken => 'API token';

  @override
  String get librarySourcePodcastSearch => 'Search iTunes';

  @override
  String get librarySourceToken => 'Plex token';

  @override
  String get librarySourcePlexSignIn => 'Sign in with Plex';

  @override
  String get librarySourcePlexWaiting => 'Waiting for plex.tv...';

  @override
  String get librarySourcePlexUser => 'Present as';

  @override
  String get librarySourcePlexPin => 'PIN';

  @override
  String get librarySourceServer => 'Server address';

  @override
  String get librarySourcePasswordKeep =>
      'Leave empty to keep the saved password';

  @override
  String get librarySourceSave => 'Save';

  @override
  String get librarySourceChecking => 'Connecting...';

  @override
  String get librarySoundCloudProOnly => 'SoundCloud Pro subscribers only';

  @override
  String get librarySoundCloudInstructions =>
      'SoundCloud only gives application keys to Pro subscribers (Artist Pro), so you bring your own key:\n1. Subscribe to SoundCloud Pro, then open soundcloud.com/you/apps (or follow developers.soundcloud.com/docs/building-with-ai).\n2. Register a new application, with any name and description.\n3. Copy its Client ID and Client Secret into the fields below.\n4. Enter the address of the profile whose public tracks and likes you want to browse, such as https://soundcloud.com/artist. To browse your own library instead, tick the sign-in option and add the redirect URI it shows to the application.\nThe secret is kept in your system\'s secure storage.';

  @override
  String get librarySoundCloudProfile => 'Profile URL';

  @override
  String get librarySoundCloudClientId => 'Client ID';

  @override
  String get librarySoundCloudClientSecret => 'Client Secret';

  @override
  String get librarySoundCloudSecretKeep =>
      'Leave empty to keep the saved secret';

  @override
  String get librarySoundCloudBrowserSignIn =>
      'Sign in with SoundCloud in my browser (my own tracks and likes)';

  @override
  String librarySoundCloudRedirectHint(String address) {
    return 'For this, add $address as a redirect URI of your SoundCloud application first. Your browser opens to approve the sign-in when you save.';
  }

  @override
  String get librarySourceWaitingForBrowser => 'Waiting for the browser...';

  @override
  String get libraryFolderKindTitle => 'What\'s in this folder?';

  @override
  String get libraryFolderKind => 'Contents';

  @override
  String get libraryFolderKindMixed => 'Mixed';

  @override
  String get libraryFolderKindMusic => 'Music';

  @override
  String get libraryFolderKindMovies => 'Movies';

  @override
  String get libraryFolderKindShows => 'TV shows';

  @override
  String get libraryFolderKindVideos => 'Videos';

  @override
  String get libraryFolderKindAudiobooks => 'Audiobooks';

  @override
  String get libraryFolderKindPodcasts => 'Podcasts';

  @override
  String get libraryLocalFolder => 'Local Folder';

  @override
  String get libraryLocalFolderHint =>
      'Music, videos, audiobooks or podcasts in a folder on this device. They are added to the Media Library, and removed from it again when they are deleted.';

  @override
  String libraryRemoveFolderConfirm(String name) {
    return 'Stop watching $name? Its files stay where they are, but leave the Media Library.';
  }

  @override
  String get libraryMediaSourcesPageHint =>
      'The folders and servers Amped plays your media from. They appear in your Media Library.';

  @override
  String get libraryLocalSources => 'Local sources';

  @override
  String get libraryLocalSourcesHint =>
      'Folders and libraries on this device. They appear in the Media Library.';

  @override
  String get sourceNotificationSettingsTitle => 'Notifications';

  @override
  String get sourceNotifyNewEpisodes => 'Notify about new episodes';

  @override
  String get sourceNotifyNewEpisodesHint =>
      'If notifications of new episodes are turned off in Preferences or in the system, you won\'t get any, whatever this is set to.';

  @override
  String get sourceDownloadSettingsTitle => 'Downloads';

  @override
  String get sourceAutoDownload => 'Automatically download new episodes';

  @override
  String get sourceAutoDownloadHint =>
      'New episodes are saved on this device when the podcast is refreshed.';

  @override
  String get sourceDeleteListened => 'Delete episodes once listened to';

  @override
  String get sourceDeleteListenedHint =>
      'Saves space. Episodes count as listened as set under Playback; they can be downloaded again.';

  @override
  String get sourceKeepEpisodes => 'Episodes to keep';

  @override
  String get sourceKeepAllEpisodes => 'Keep all';

  @override
  String get downloadsEmpty => 'Nothing is downloaded.';

  @override
  String downloadsTotal(String size) {
    return 'Using $size';
  }

  @override
  String get downloadsRetry => 'Retry';

  @override
  String get downloadsCancel => 'Cancel';

  @override
  String get downloadsFailed => 'Failed';

  @override
  String get downloadsQueued => 'Waiting';

  @override
  String get downloadsPaused => 'Paused';

  @override
  String get downloadsPause => 'Pause download';

  @override
  String get downloadsResume => 'Resume download';

  @override
  String sourceKeepEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Newest $count episodes',
      one: 'Newest episode',
    );
    return '$_temp0';
  }

  @override
  String libraryRemovePodcastConfirm(String name) {
    return 'Remove $name?';
  }

  @override
  String libraryRemovePodcastDownloadsConfirm(
    String name,
    int count,
    String size,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloaded episodes',
      one: 'downloaded episode',
    );
    return 'Remove $name? Its $_temp0 ($size) will be deleted too.';
  }

  @override
  String sourceDownloadsUsage(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes downloaded',
      one: '1 episode downloaded',
    );
    return '$_temp0, using $size.';
  }

  @override
  String get sourceDeleteDownloads => 'Delete downloaded episodes';

  @override
  String sourceDeleteDownloadsConfirm(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'all $count downloaded episodes',
      one: 'the downloaded episode',
    );
    return 'Delete $_temp0 and free $size? The podcast stays subscribed.';
  }

  @override
  String get downloadsStorageHeading => 'Storage';

  @override
  String downloadsStorageTitle(String free, String total) {
    return '$free free of $total';
  }

  @override
  String get downloadsStorageOther => 'Other apps and system';

  @override
  String get downloadsStorageFree => 'Free';

  @override
  String downloadsStorageEntry(String label, String size) {
    return '$label · $size';
  }

  @override
  String get downloadsAll => 'All downloads';

  @override
  String get downloadsWifiOnly => 'Download on Wi-Fi only';

  @override
  String get downloadsWifiOnlyHint =>
      'Downloads wait while you\'re on a mobile network.';

  @override
  String get downloadsLimit => 'Storage limit';

  @override
  String get downloadsLimitHint =>
      'Automatic downloads wait once downloads take this much.';

  @override
  String get downloadsNoLimit => 'No limit';

  @override
  String get downloadsNewPodcasts => 'New podcasts';

  @override
  String get downloadsNewPodcastsHint =>
      'What a podcast you subscribe to starts with. Change one you have in Media Sources.';

  @override
  String get downloadsSectionPodcasts => 'Podcasts';

  @override
  String get downloadsSectionMusic => 'Music';

  @override
  String downloadsSectionSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0 · $size';
  }

  @override
  String downloadsSelected(int count) {
    return '$count selected';
  }

  @override
  String get downloadsSelectAll => 'Select all';

  @override
  String get downloadsSelectListened => 'Select listened';

  @override
  String get downloadsDeleteSelected => 'Delete selected';

  @override
  String downloadsListenedPercent(int percent) {
    return '$percent% listened';
  }

  @override
  String get downloadsListened => 'Listened';

  @override
  String get libraryAddSource => 'Add source';

  @override
  String libraryRemoveConfirm(String name) {
    return 'Remove $name? Its saved sign-in is forgotten.';
  }

  @override
  String shareStep(int step, String name) {
    return 'Step $step of 4: $name';
  }

  @override
  String get shareStepServer => 'Server';

  @override
  String get shareStepSignIn => 'Sign in';

  @override
  String get shareStepFolder => 'Folder';

  @override
  String get shareStepFinish => 'Finish';

  @override
  String get shareNext => 'Next';

  @override
  String get shareServerHintSamba =>
      'The name or IP address of the NAS or computer, such as nas.local. You can also paste an smb:// address.';

  @override
  String get shareServerHintWebdav =>
      'The address from the server\'s WebDAV settings. You can also paste a full https:// URL.';

  @override
  String get shareUseFolder => 'Use this folder';

  @override
  String get shareAdd => 'Add';

  @override
  String get shareHttps => 'Use HTTPS (encrypted)';

  @override
  String get sharePort => 'Port (optional)';

  @override
  String get shareGuest => 'Sign in as a guest';

  @override
  String get shareDomain => 'Domain (optional)';

  @override
  String get shareSmbVersion => 'SMB version';

  @override
  String get shareSmbAutomatic => 'Automatic (SMB 1 to 2.1)';

  @override
  String get shareSmb1 => 'SMB 1 only';

  @override
  String get shareSmbVersionHelp =>
      'Amped speaks SMB 1 to 2.1. Servers that only allow SMB 3 cannot be used.';

  @override
  String get sharePasswordNeeded =>
      'The server, port or encryption changed, so type the password again. Amped only sends a saved password to the server it was saved for.';

  @override
  String get sharePasswordUnreadable =>
      'The saved password could not be read. Type it again.';

  @override
  String get shareNoHost => 'Type the server\'s name or address.';

  @override
  String get shareInvalidPort => 'The port is a number from 1 to 65535.';

  @override
  String get shareNoUser => 'Type a username, or sign in as a guest.';

  @override
  String get shareNoShare => 'Type the name of a share.';

  @override
  String get shareFolderPath => 'Folder path';

  @override
  String get shareFolderHint => 'Open the folder to add, or type its path.';

  @override
  String get shareFolderUp => 'Up one folder';

  @override
  String shareTarget(String server, String folder) {
    return '$server / $folder';
  }

  @override
  String get shareNoList =>
      'This server does not list its shares. Type the share and folder, such as Media/Music.';

  @override
  String get shareNoFolders => 'No folders inside this one.';

  @override
  String shareReaching(String host) {
    return 'Looking for $host...';
  }

  @override
  String get shareSigningIn => 'Signing in...';

  @override
  String get shareReading => 'Reading the folder...';

  @override
  String get shareSearching => 'Looking for something to play...';

  @override
  String get shareFound => 'Found something to play.';

  @override
  String get shareNothing =>
      'Nothing playable was found here. You can still use this folder.';

  @override
  String get shareUnchecked =>
      'Could not check the folder for something to play. You can still use it.';

  @override
  String get shareRetry => 'Try again';

  @override
  String get shareProblemHostNotFound =>
      'The server was not found. Check the name, and that the server is on.';

  @override
  String get shareProblemUnreachable =>
      'Nothing answers at that address and port. Check that the server is on and file sharing is turned on.';

  @override
  String get shareProblemUnreachableSamba =>
      'Nothing answers at that address. Check that the server is on and file sharing is turned on.';

  @override
  String get shareProblemTimedOut =>
      'The server took too long to answer. Check that it is on and can be reached from this device.';

  @override
  String get shareProblemCertificate =>
      'The server\'s certificate is not accepted.';

  @override
  String get shareProblemLogin => 'The username or password was refused.';

  @override
  String get shareProblemGuest => 'The server does not let guests in.';

  @override
  String get shareProblemVersion =>
      'Could not agree on an SMB version. Amped speaks SMB 1 to 2.1, so a server that only allows SMB 3 cannot be used.';

  @override
  String get shareProblemNoFolder => 'There is no such folder.';

  @override
  String get shareProblemForbidden =>
      'You are not allowed to read this folder.';

  @override
  String get shareProblemOther => 'That did not work.';

  @override
  String get libraryOnThisDevice => 'On this device';

  @override
  String get libraryMediaServers => 'Media servers';

  @override
  String get libraryNetworkFolders => 'Network folders';

  @override
  String get libraryOnlineSources => 'Online';

  @override
  String get libraryLocalFolderRowHint =>
      'Music, videos, audiobooks or podcasts';
}
