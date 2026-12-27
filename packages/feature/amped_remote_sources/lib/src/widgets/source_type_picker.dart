import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "source_choice.dart";

/// The kinds of source that feed the [kind] of section of the Media Library.
Set<RemoteSourceType> sourceTypesFor(LibrarySourceKind kind) => switch (kind) {
  LibrarySourceKind.videos => const {
    RemoteSourceType.plex,
    RemoteSourceType.jellyfin,
    RemoteSourceType.smb,
    RemoteSourceType.webdav,
  },
  LibrarySourceKind.remote => const {
    RemoteSourceType.navidrome,
    RemoteSourceType.plex,
    RemoteSourceType.jellyfin,
    RemoteSourceType.smb,
    RemoteSourceType.webdav,
    RemoteSourceType.soundcloud,
  },
  LibrarySourceKind.podcasts => const {
    RemoteSourceType.audiobookshelf,
    RemoteSourceType.smb,
    RemoteSourceType.webdav,
    RemoteSourceType.podcast,
  },
  LibrarySourceKind.audiobooks => const {
    RemoteSourceType.audiobookshelf,
    RemoteSourceType.smb,
    RemoteSourceType.webdav,
  },
  LibrarySourceKind.local ||
  LibrarySourceKind.playlists ||
  LibrarySourceKind.statistics ||
  LibrarySourceKind.discs ||
  LibrarySourceKind.radio => const {},
};

/// The kinds of source that can be added, each with what it brings, grouped
/// by what the person has.
class SourceTypePicker extends StatelessWidget {
  const SourceTypePicker({
    required this.onPicked,
    this.handheld = false,
    this.first = const [],
    this.types,
    super.key,
  });

  final ValueChanged<RemoteSourceType> onPicked;

  /// Whether it is shown on a phone or tablet.
  final bool handheld;

  /// Choices of its own, for what is on this device.
  final List<Widget> first;

  /// The only kinds to offer, or null for all of them.
  final Set<RemoteSourceType>? types;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final groups = [
      (l10n.libraryOnThisDevice, first),
      for (final group in _Group.values)
        (
          switch (group) {
            _Group.servers => l10n.libraryMediaServers,
            _Group.folders => l10n.libraryNetworkFolders,
            _Group.online => l10n.libraryOnlineSources,
          },
          [
            for (final type in group.types)
              if (types?.contains(type) ?? true)
                SourceChoice(
                  key: ValueKey(type),
                  leading: SourceTypeIcon(type),
                  title: type.title(localizations),
                  description: type.description(
                    localizations,
                    handheld: handheld,
                  ),
                  onTap: () => onPicked(type),
                ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final (title, choices) in groups)
          if (choices.isNotEmpty)
            SourceChoiceGroup(title: title, choices: choices),
      ],
    );
  }
}

/// What the person has, and the kinds of source that read it.
enum _Group {
  servers([
    RemoteSourceType.navidrome,
    RemoteSourceType.plex,
    RemoteSourceType.jellyfin,
    RemoteSourceType.audiobookshelf,
  ]),
  folders([RemoteSourceType.smb, RemoteSourceType.webdav]),
  online([RemoteSourceType.soundcloud, RemoteSourceType.podcast]);

  const _Group(this.types);

  final List<RemoteSourceType> types;
}
