import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/widgets.dart";

import "../services/media_library.dart";
import "bookmark.dart";
import "remote_source_type.dart";
import "source_settings.dart";

/// What a [LibrarySourceSection] groups: decides the section's heading and
/// lets later source types (Navidrome, Plex, ...) add sections of their own.
enum LibrarySourceKind {
  local,
  videos,
  remote,
  playlists,
  podcasts,
  audiobooks,
  statistics,

  /// The optical discs in the drives.
  discs,

  /// Internet radio stations.
  radio,
}

/// Which play statistics list a source of the "Statistics" section shows.
enum PlayList { mostPlayed, recentlyPlayed, videos, podcasts }

/// One browsable source in the Media Library's tree, such as the local
/// library or a URL that was added.
///
/// A source type plugs in by providing [LibrarySource]s through a
/// [LibrarySourceSection]. A source with a [library] is browsed with the
/// artist, album and track panes; one without shows a message instead until
/// its type can list tracks.
/// Work that is going on for a source or one of its tracks, such as a disc
/// being ripped: how far it is and what step it is on.
@immutable
class SourceWork {
  const SourceWork({required this.label, this.fraction});

  /// What is being done, already worded for the user ("Ripping 43%").
  final String label;

  /// How far it is, 0 to 1; null when it has no measure (waiting, done).
  final double? fraction;

  @override
  bool operator ==(Object other) =>
      other is SourceWork && other.label == label && other.fraction == fraction;

  @override
  int get hashCode => Object.hash(label, fraction);
}

/// A playlist that the server of a source keeps.
class ServerPlaylistView {
  const ServerPlaylistView({
    required this.name,
    this.tracks,
    this.read,
    this.sourceId = "",
    this.playlistId = "",
    this.editable = false,
  });

  /// The source whose server keeps it, and what the server calls it.
  final String sourceId;
  final String playlistId;

  /// Whether tracks of the same server can be added to it; a playlist made by
  /// rules takes none.
  final bool editable;

  /// Its name on the server.
  final String name;

  /// Its tracks in the server's order; null until they have been read.
  final List<TrackTags>? tracks;

  /// Reads the tracks, unless that was done already; null when they could
  /// not be read.
  final Future<List<TrackTags>?> Function()? read;
}

class LibrarySource {
  const LibrarySource({
    required this.id,
    required this.label,
    this.library,
    this.playlistId,
    this.serverPlaylist,
    this.error,
    this.needsLogin = false,
    this.onOpen,
    this.podcast = false,
    this.completion = const PodcastCompletion(),
    this.audiobooks = false,
    this.movies = false,
    this.lists = const {},
    this.shows = false,
    this.plainVideos = false,
    this.playList,
    this.bookmarks,
    this.type,
    this.icon,
    this.emptyMessage,
    this.hasMenu = false,
    this.work,
    this.page,
  });

  /// Stable across runs and unique among all sources.
  final String id;

  final String label;

  /// The tracks of this source, or null when it can't be browsed yet.
  final MediaLibrary? library;

  /// The id of the saved playlist this source lists, or null.
  final int? playlistId;

  /// The server's playlist this source lists, or null. It has no [library];
  /// [onOpen] reads its tracks.
  final ServerPlaylistView? serverPlaylist;

  /// Why [library] couldn't be loaded, shown in place of the tracks.
  final SourceFailure? error;

  /// Whether [error] is a login that was lost or refused, which loading again
  /// can't mend: the user has to sign in again.
  final bool needsLogin;

  /// Called when the source is picked in the tree, to load its tracks the
  /// first time.
  final VoidCallback? onOpen;

  /// Whether the tracks are podcast episodes, browsed by podcast in a
  /// sortable list of episodes instead of by artist and album.
  final bool podcast;

  /// When an episode of it counts as played.
  final PodcastCompletion completion;

  /// Whether the tracks are the audio files of audiobooks (shown as
  /// podcasts are, as books and their parts).
  final bool audiobooks;

  /// Whether these are the movies of a server: a plain list, with no show or
  /// season to browse by.
  final bool movies;

  /// The server's playlists of these movies, with the paths of their items.
  final Map<String, List<String>> lists;

  /// Whether these are the TV shows of a server, browsed by show and season.
  final bool shows;

  /// Whether these are video files that are not known as movies or episodes:
  /// a table of titles and lengths.
  final bool plainVideos;

  /// The play statistics list this source shows, or null.
  final PlayList? playList;

  /// The kind of bookmarks this source lists, or null.
  final BookmarkKind? bookmarks;

  /// The kind of server this source is of, whose logo stands for it, or null.
  final RemoteSourceType? type;

  /// What stands for a source that is of no server, where its section's icon
  /// would say too little.
  final IconData? icon;

  /// What to say when [library] has no tracks, where the usual message says
  /// too little.
  final String? emptyMessage;

  /// Whether it has a menu though it is of no server, such as a folder of the
  /// phone.
  final bool hasMenu;

  /// What is being done for the source now, shown in the tree; null when
  /// nothing is.
  final SourceWork? work;

  /// What the pane shows in place of the artist, album and track panes, for
  /// a source that is no list of tracks, such as the radio directory.
  final WidgetBuilder? page;
}

/// A row under a section's sources that does something when clicked, such
/// as importing a playlist.
class LibrarySectionAction {
  const LibrarySectionAction(
    this.label,
    this.onTap, {
    this.icon,
    this.shortLabel,
    this.enabled = true,
    this.inPane = false,
    this.onDrop,
  });

  final String label;

  /// What a narrow button says in place of [label], if it needs less.
  final String? shortLabel;
  final VoidCallback onTap;

  final IconData? icon;

  /// Whether it can be tapped; a button that can't is dimmed.
  final bool enabled;

  /// Whether a section with no sources shows it under its empty message,
  /// where the sources would be, instead of among the tabs: for what is
  /// needed before it can have any, as access to the Music library.
  final bool inPane;

  /// Takes the files of tracks dragged onto it; null where it takes none.
  final void Function(List<String> paths)? onDrop;
}

/// A top-level node of the source tree and the sources under it.
class LibrarySourceSection {
  const LibrarySourceSection({
    required this.id,
    required this.kind,
    required this.sources,
    this.label,
    this.actions = const [],
  });

  final String id;
  final LibrarySourceKind kind;

  /// The heading, or null for the section's default one for its [kind].
  final String? label;

  final List<LibrarySource> sources;

  /// Rows after the sources.
  final List<LibrarySectionAction> actions;
}

/// The id of the local source.
const localSourceId = "local";

/// The sections of the tree for the local library plus the other [sections]
/// that were added.
List<LibrarySourceSection> librarySections(
  MediaLibrary local, {
  String localLabel = "Local",
  List<LibrarySourceSection> others = const [],
}) => [
  LibrarySourceSection(
    id: "local",
    kind: LibrarySourceKind.local,
    sources: [
      LibrarySource(id: localSourceId, label: localLabel, library: local),
    ],
  ),
  ...others,
];

/// The id of the section of remote sources that aren't podcasts.
const remoteSectionId = "remote";

/// The id of the "Videos" section.
const videosSectionId = "videos";

/// What the id of a source of the "Videos" section starts with; the rest is
/// the id of the source whose videos it lists.
const videoSourcePrefix = "videos:";

/// The ids of the sources listing the movies and the TV shows of every source.
/// The first is the one "All videos" had, so it stays picked.
const allMoviesSourceId = "videos:all";
const allShowsSourceId = "videos:all:shows";

/// The id of the "Podcasts" section.
const podcastsSectionId = "podcasts";

/// The id of the "Audiobooks" section.
const audiobooksSectionId = "audiobooks";

/// What the id of an audiobooks source starts with; the rest is the id of
/// the server it is of.
const bookSourcePrefix = "books:";

/// The ids of the sources of the audiobooks and the podcasts in local folders.
const localBooksSourceId = "books:local";
const localPodcastsSourceId = "podcasts:local";

/// What the id of a source that lists a server's playlist starts with.
const serverPlaylistSourcePrefix = "serverPlaylist:";

/// The id of the "Playlists" section.
const playlistsSectionId = "playlists";

/// What the id of a saved playlist's source starts with.
const playlistSourcePrefix = "playlist:";

/// The id of the "Radio" section.
const radioSectionId = "radio";

/// The id of the radio source that browses the station directory.
const radioBrowseSourceId = "radio:browse";

/// The id of the radio source that lists the stations kept as favorites.
const radioFavoritesSourceId = "radio:favorites";

/// The id of the "Statistics" section.
const statisticsSectionId = "statistics";

/// What the id of a source of the "Statistics" section starts with.
const statisticsSourcePrefix = "stats:";

/// A podcast held by a server, as the source manager
/// finds it.
class ServerPodcast {
  const ServerPodcast({
    required this.sourceId,
    required this.server,
    required this.itemId,
    required this.title,
    required this.episodes,
  });

  final String sourceId;

  /// The name the server's source goes by.
  final String server;

  /// What the server calls the podcast.
  final String itemId;
  final String title;

  /// The locations of its episodes.
  final List<String> episodes;
}
