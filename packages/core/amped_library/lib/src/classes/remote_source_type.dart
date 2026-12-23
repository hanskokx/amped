import "package:amped_l10n/amped_l10n.dart";

import "folder_kind.dart";

/// The kinds of remote source that can be added. Plex, Jellyfin and SoundCloud add
/// theirs here, with a [RemoteLibrarySource] each.
enum RemoteSourceType {
  navidrome,
  soundcloud,
  plex,
  jellyfin,
  podcast,
  audiobookshelf,

  /// A folder on a Samba share.
  smb,

  /// A folder on a WebDAV server.
  webdav;

  /// Whether it is a folder on a network share, whose [FolderKind] says what
  /// it holds.
  bool get isShare => this == smb || this == webdav;
}

/// What Preferences calls a [RemoteSourceType].
extension RemoteSourceTypeText on RemoteSourceType {
  String title(AppLocalizations localizations) => switch (this) {
    RemoteSourceType.navidrome => localizations.libraryTypeNavidrome,
    RemoteSourceType.podcast => localizations.libraryTypePodcast,
    // Product names, the same in every language.
    RemoteSourceType.soundcloud => "SoundCloud",
    RemoteSourceType.plex => "Plex",
    RemoteSourceType.jellyfin => "Jellyfin",
    RemoteSourceType.audiobookshelf => "Audiobookshelf",
    RemoteSourceType.smb => localizations.libraryTypeSamba,
    RemoteSourceType.webdav => "WebDAV",
  };

  /// What it brings. A phone or tablet ([handheld]) plays no video.
  String description(
    AppLocalizations localizations, {
    bool handheld = false,
  }) => switch (this) {
    RemoteSourceType.navidrome => localizations.libraryDescribeNavidrome,
    RemoteSourceType.soundcloud => localizations.libraryDescribeSoundCloud,
    RemoteSourceType.plex =>
      handheld
          ? localizations.mobileDescribePlex
          : localizations.libraryDescribePlex,
    RemoteSourceType.jellyfin =>
      handheld
          ? localizations.mobileDescribeJellyfin
          : localizations.libraryDescribeJellyfin,
    RemoteSourceType.podcast => localizations.libraryDescribePodcast,
    RemoteSourceType.audiobookshelf =>
      localizations.libraryDescribeAudiobookshelf,
    RemoteSourceType.smb => localizations.libraryDescribeSamba,
    RemoteSourceType.webdav => localizations.libraryDescribeWebDav,
  };
}
