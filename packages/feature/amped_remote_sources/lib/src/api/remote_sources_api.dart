import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";

/// What the source form saves: a new source of one kind, or the changes to
/// one that exists.
sealed class SourceSave {
  const SourceSave({required this.name, required this.settings});

  final String name;
  final SourceSettings settings;
}

class AddPodcast extends SourceSave {
  const AddPodcast({
    required super.name,
    required super.settings,
    required this.feed,
  });

  final String feed;
}

/// A podcast added to a remote source's server, instead of to this device.
class SubscribePodcast extends SourceSave {
  const SubscribePodcast({
    required super.name,
    required super.settings,
    required this.feed,
    required this.sourceId,
  });

  final String feed;

  /// The remote source whose server subscribes to the podcast.
  final String sourceId;
}

class AddAudiobookshelf extends SourceSave {
  const AddAudiobookshelf({
    required super.name,
    required super.settings,
    required this.server,
    required this.token,
  });

  final String server;
  final String token;
}

class AddPlex extends SourceSave {
  const AddPlex({
    required super.name,
    required super.settings,
    required this.server,
    required this.token,
    this.account,
  });

  final String server;
  final String token;

  /// The Plex Home user presented as, or null for the account's own.
  final String? account;
}

class AddJellyfin extends SourceSave {
  const AddJellyfin({
    required super.name,
    required super.settings,
    required this.server,
    required this.user,
    required this.password,
  });

  final String server;
  final String user;
  final String password;
}

class AddSoundCloud extends SourceSave {
  const AddSoundCloud({
    required super.name,
    required super.settings,
    required this.profile,
    required this.clientId,
    required this.clientSecret,
    required this.browserSignIn,
  });

  final String profile;
  final String clientId;
  final String clientSecret;
  final bool browserSignIn;
}

class AddNavidrome extends SourceSave {
  const AddNavidrome({
    required super.name,
    required super.settings,
    required this.server,
    required this.user,
    required this.password,
  });

  final String server;
  final String user;
  final String password;
}

/// A folder on a Samba or WebDAV share.
class AddShare extends SourceSave {
  const AddShare({
    required super.name,
    required super.settings,
    required this.type,
    required this.url,
    required this.user,
    required this.password,
    required this.kind,
  });

  final RemoteSourceType type;

  /// The folder's URL, without credentials.
  final String url;

  /// `DOMAIN;name` for a Windows domain, or empty for a guest.
  final String user;
  final String password;
  final FolderKind kind;
}

class EditSource extends SourceSave {
  const EditSource({
    required this.id,
    required super.name,
    required super.settings,
    required this.server,
    required this.user,
    this.account,
    this.password,
    this.browserSignIn = false,
    this.kind,
  });

  final String id;

  /// What a share's folder holds, or null to keep it.
  final FolderKind? kind;

  /// The Plex Home user switched to, or null to keep the one saved.
  final String? account;
  final String server;
  final String user;

  /// The new password, or null to keep the one saved.
  final String? password;

  /// Whether to sign in to SoundCloud in the browser again.
  final bool browserSignIn;
}

/// What signing in to Plex found: the token, the address of the first
/// server of the account (or null), and the users of its Plex Home.
typedef PlexSignInResult = ({
  String token,
  String? server,
  List<PlexUser> users,
});

/// Adding, changing and removing the user's remote sources, with every
/// call's outcome as a `Result`. An error's message is what the form shows.
class RemoteSourcesApi {
  RemoteSourcesApi(this._sources, {ItunesSearch Function()? search})
    : _search = search ?? ItunesSearch.new;

  final LibrarySourceManager _sources;

  /// Makes the client a podcast search uses.
  final ItunesSearch Function() _search;

  /// Contacts the server, and saves the source when it answers.
  Future<Result<void, AppError>> save(SourceSave request) => Guard.run(
    () => switch (request) {
      AddPodcast() => _sources.addPodcast(
        name: request.name,
        feed: request.feed,
        settings: request.settings,
      ),
      SubscribePodcast() => _sources.subscribePodcast(
        id: request.sourceId,
        name: request.name,
        feed: request.feed,
      ),
      AddAudiobookshelf() => _sources.addAudiobookshelf(
        name: request.name,
        server: request.server,
        token: request.token,
        settings: request.settings,
      ),
      AddPlex() => _sources.addPlex(
        name: request.name,
        server: request.server,
        token: request.token,
        account: request.account,
        settings: request.settings,
      ),
      AddJellyfin() => _sources.addJellyfin(
        name: request.name,
        server: request.server,
        user: request.user,
        password: request.password,
        settings: request.settings,
      ),
      AddSoundCloud() => _sources.addSoundCloud(
        name: request.name,
        profile: request.profile,
        clientId: request.clientId,
        clientSecret: request.clientSecret,
        browserSignIn: request.browserSignIn,
        settings: request.settings,
      ),
      AddNavidrome() => _sources.addNavidrome(
        name: request.name,
        server: request.server,
        user: request.user,
        password: request.password,
        settings: request.settings,
      ),
      AddShare() => _sources.addShare(
        type: request.type,
        name: request.name,
        url: request.url,
        user: request.user,
        password: request.password,
        kind: request.kind,
        settings: request.settings,
      ),
      EditSource() => _sources.edit(
        request.id,
        name: request.name,
        server: request.server,
        user: request.user,
        account: request.account,
        password: request.password,
        kind: request.kind,
        settings: request.settings,
        browserSignIn: request.browserSignIn,
      ),
    },
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "save",
  );

  /// The saved password of the source [id], for a test of what is edited
  /// without typing it again. Never to be shown or logged.
  Future<Result<String?, AppError>> savedPassword(String id) => Guard.run(
    () => _sources.savedPassword(id),
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "savedPassword",
  );

  /// Opens plex.tv in the browser and waits for the user to approve.
  Future<Result<PlexSignInResult, AppError>> signInToPlex() => Guard.run(
    _sources.signInToPlex,
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "signInToPlex",
  );

  /// The Home users of the Plex source [id], found with its saved token.
  Future<Result<PlexSignInResult, AppError>> plexHomeUsers(String id) =>
      Guard.run(
        () async {
          final found = await _sources.plexHomeUsers(id);
          if (found == null) {
            throw const SourceException("This source has no Plex sign-in.");
          }
          return (token: found.token, server: null, users: found.users);
        },
        map: _mapException,
        module: "RemoteSourcesApi",
        method: "plexHomeUsers",
      );

  /// The token to use as [user] of the signed-in Plex Home.
  Future<Result<String, AppError>> switchPlexUser(
    String token,
    PlexUser user, {
    String? pin,
  }) => Guard.run(
    () => _sources.switchPlexUser(token, user, pin: pin),
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "switchPlexUser",
  );

  /// The podcasts that match [term], without the ones the user is already
  /// subscribed to: a podcast source's feed is the one it was added with, so
  /// a result whose feed is one of them is a duplicate.
  Future<Result<List<PodcastSearchResult>, AppError>> searchPodcasts(
    String term,
  ) => Guard.run(
    () async {
      final subscribed = {
        for (final remote in _sources.remotes)
          if (remote.type == RemoteSourceType.podcast)
            RssClient.normalizeFeed(remote.server),
      };
      final search = _search();
      try {
        final results = await search.search(term);
        return [
          for (final result in results)
            if (!subscribed.contains(RssClient.normalizeFeed(result.feed)))
              result,
        ];
      } finally {
        search.close();
      }
    },
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "searchPodcasts",
  );

  /// What the feed of a podcast says of it, for a search result's details.
  Future<Result<Podcast, AppError>> podcastDetails(String feed) => Guard.run(
    () async {
      final client = RssClient(feed: feed);
      try {
        return await client.podcast();
      } finally {
        client.close();
      }
    },
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "podcastDetails",
  );

  Future<Result<void, AppError>> remove(String id) => Guard.run(
    () => _sources.remove(id),
    map: _mapException,
    module: "RemoteSourcesApi",
    method: "remove",
  );

  /// The remote sources whose servers can subscribe to a podcast, for the
  /// podcast form to offer next to this device.
  Future<Result<List<RemoteSourceConfig>, AppError>> podcastSubscribers() =>
      Guard.run(
        _sources.podcastSubscribers,
        map: _mapException,
        module: "RemoteSourcesApi",
        method: "podcastSubscribers",
      );

  /// The source types' own exceptions say why in words the user can read.
  static AppError? _mapException(Exception exception) => switch (exception) {
    RemoteAuthException(:final message) => AuthError(
      message,
      cause: exception,
    ),
    SourceException(:final message) => UnexpectedError(
      message,
      cause: exception,
    ),
    _ => null,
  };
}
