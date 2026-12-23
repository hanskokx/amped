import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart" show Uint8List;
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../dialogs/remote_login_page.dart";
import "../dialogs/resume_page.dart";
import "../player/player_state.dart";

/// What the player and the playlist ask of the sources on a phone: the
/// ratings of the items (fetched when a menu or a track needs them), where an
/// episode was left off (and the offer to go on from there), and the count of
/// plays.
class MobilePlaybackSources {
  MobilePlaybackSources({
    required this.player,
    required this.sources,
    required this.ratings,
    required this.playStats,
    required this.localizations,
    required this._showMessage,
    required this._context,
    required this._resolveLocation,
    required this._artworkOf,
    required this._isDeviceSong,
  });

  final PlayerState player;
  final LibrarySourceManager sources;
  final Ratings ratings;
  final PlayStats playStats;
  final AppLocalizations localizations;

  final void Function(String message) _showMessage;

  /// Where dialogs open; null before there is a screen.
  final BuildContext? Function() _context;

  /// The address to play a location from.
  final Future<String> Function(String location) _resolveLocation;

  /// The cover of a source track.
  final Future<Uint8List?> Function(String location) _artworkOf;

  /// Whether [location] is a song of the phone's Music library, which keeps
  /// no place in its songs for us.
  final bool Function(String location) _isDeviceSong;

  /// Counts a play of [entry] in the statistics: a song or a podcast episode
  /// (audiobooks are not counted).
  void countPlay(PlaylistEntry entry) {
    final location = entry.location;
    if (sources.isBook(location)) return;
    unawaited(
      playStats.record(
        location,
        sources.isPodcast(location) ? PlayKind.podcast : PlayKind.music,
        title: entry.trackTitle ?? entry.title,
        artist: entry.artist,
        album: entry.album,
      ),
    );
  }

  /// The choices of a "Rate" menu for the items at [locations].
  List<NativeMenuItem> ratingItems(List<String> locations) =>
      LibraryMenu.ratingItems(
        ratings,
        localizations,
        locations,
        onRate: rate,
      );

  /// Rates [locations] with [stars], 0 for none, and says so when a server
  /// didn't take it.
  Future<void> rate(List<String> locations, int stars) async {
    await ratings.rate(locations, stars);
    if (locations.any((location) => ratings.ratingOf(location) != stars)) {
      _showMessage(localizations.mobileRatingFailed);
    }
  }

  /// Fetches what is needed to show the server's ratings of [locations]:
  /// items of the playlist whose source wasn't looked at yet in this run.
  Future<void> loadRatings(Iterable<String> locations) => Future.wait([
    for (final location in locations) sources.loadRating(location),
  ]);

  /// How long the playlist's track menu waits for a server before it opens
  /// without knowing the ratings.
  static const Duration ratingWait = Duration(seconds: 2);

  /// The item whose rating was last asked for.
  String? _ratingAskedFor;

  /// When an item starts to play, loads its source if that is needed to know
  /// its rating.
  void loadPlayingRating() {
    final location = player.playing
        ? player.playlist.currentEntry?.location
        : null;
    if (location == null || location == _ratingAskedFor) return;
    _ratingAskedFor = location;
    unawaited(loadRatings([location]));
  }

  /// Lets the player and playlist play what the sources hold: their
  /// addresses, covers and how far an episode was heard.
  void attach() {
    SourceLocation.resolver = _resolveLocation;
    SourceLocation.shareResolver = sources.shareUrl;
    sources.loginPrompt = promptLogin;
    SourceLocation.shareSignIn =
        (location, error, {required isWanted, required onChecking}) async =>
            _dialogContext == null
            ? ShareSignIn.unavailable
            : await sources.signInToShare(
                location,
                error,
                isWanted: isWanted,
                onChecking: onChecking,
              );
    SourceLocation.shareCheck = sources.isShareItem;
    SourceLocation.artworkResolver = _artworkOf;
    player.keepsPlace = sources.keepsProgress;
    player.resumeOffer = offerResume;
    player.playCounter = countPlay;
    sources.downloads?.inUse = (location) =>
        (player.playing || player.paused) &&
        player.playlist.currentEntry?.location == location;
    player.downloads = sources.downloads;
    player.progressReporter = (entry, position, length, {required finished}) {
      // The Music library keeps no place in its songs for us.
      if (_isDeviceSong(entry.location)) return;
      unawaited(
        sources.saveProgress(
          entry.location,
          position,
          length,
          finished: finished,
        ),
      );
    };
  }

  /// Where a dialog can open now; null when there is no screen, or the app is
  /// in the background and there is nobody to ask.
  BuildContext? get _dialogContext {
    final context = _context();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return context == null ||
            !context.mounted ||
            (lifecycle != null && lifecycle != AppLifecycleState.resumed)
        ? null
        : context;
  }

  /// The sign-in dialog that is open.
  DialogRoute<void>? _loginDialog;

  late final RemoteLoginQueue _logins = RemoteLoginQueue(
    show: _showLogin,
    close: () {
      final open = _loginDialog;
      _loginDialog = null;
      if (open != null && open.isActive) open.navigator?.removeRoute(open);
    },
  );

  /// Asks for the login of a network share in a dialog; null when it is
  /// cancelled. Asked one at a time ([RemoteLoginQueue]), and not at all while
  /// there is nobody to ask.
  Future<RemoteLogin?> promptLogin(RemoteLoginRequest request) =>
      _logins.ask(request);

  bool _showLogin(RemoteLoginRequest request) {
    final context = _dialogContext;
    if (context == null) return false;
    final dialog = _loginDialog = DialogRoute<void>(
      context: context,
      // A tap beside it must not lose what was typed.
      barrierDismissible: false,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 440,
          height: 340,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  localizations.remoteLoginTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: RemoteLoginPage(
                  request: request,
                  onAnswer: _logins.answer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // Closed with the system's back button: a Cancel. After an answer, or when
    // it gave way to another question, that is settled already.
    unawaited(
      Navigator.of(context, rootNavigator: true).push(dialog).then((_) {
        if (identical(_loginDialog, dialog)) {
          _loginDialog = null;
          _logins.answer(null);
        }
      }),
    );
    return true;
  }

  Future<Duration?> offerResume(PlaylistEntry entry) async {
    if (_isDeviceSong(entry.location)) return null;
    final position = await sources.resumePosition(entry.location);
    // Seconds into an episode are not worth a question.
    if (position == null || position < const Duration(seconds: 10)) {
      return null;
    }
    if (player.autoResume) return position;
    // In the background there is nobody to ask, and the music must go on:
    // it continues where it was left.
    final context = _dialogContext;
    if (context == null || !context.mounted) return position;
    final title = entry.title.isEmpty ? entry.location : entry.title;
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations.resumeTitle),
        content: Text(
          localizations.resumePrompt(title, ResumePage.clock(position)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localizations.resumeStartOver),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localizations.resumeContinue),
          ),
        ],
      ),
    );
    return resume ?? false ? position : null;
  }
}
