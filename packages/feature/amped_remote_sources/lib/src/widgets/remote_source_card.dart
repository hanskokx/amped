import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "source_cover.dart";
import "source_panel.dart";

/// An added source: what and where it is, and how loading it went. Pressing
/// it edits it; it is removed from its settings.
class RemoteSourceCard extends StatelessWidget {
  const RemoteSourceCard({
    required this.source,
    required this.onEdit,
    this.loading = false,
    this.error,
    this.cover,
    super.key,
  });

  final RemoteSourceConfig source;
  final VoidCallback onEdit;

  /// Whether the source's tracks are loading.
  final bool loading;

  /// Why they couldn't be loaded, or null.
  final SourceFailure? error;

  /// The show's cover, for a podcast.
  final Future<Uint8List?> Function()? cover;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final address = switch (source.type) {
      RemoteSourceType.navidrome ||
      RemoteSourceType.jellyfin => "${source.user} · ${source.server}",
      // Plex signs in with a token; who it presents as is the Home user.
      RemoteSourceType.plex when source.account != null =>
        "${source.account} · ${source.server}",
      // The options of a share's URL are not part of its address.
      RemoteSourceType.smb ||
      RemoteSourceType.webdav => source.server.split("?").first,
      // Their "user" is a stand-in, or an application's key.
      _ => source.server,
    };
    final error = this.error;
    return SourcePanel(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                SourceCover(type: source.type, cover: cover),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        source.name,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        "${source.type.title(localizations)} · $address",
                        style: quiet,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (loading)
                        Text(l10n.librarySourceLoading, style: quiet)
                      else if (error != null)
                        Text(
                          error.describe(localizations),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                PlatformIconButton(
                  icon: const PlatformGlyph(Icons.edit_outlined, size: 20),
                  tooltip: localizations.libraryEditSource,
                  onPressed: onEdit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
