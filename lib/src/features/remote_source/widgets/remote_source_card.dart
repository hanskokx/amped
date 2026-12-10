import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../library/library_source_manager.dart";
import "../../../library/remote_source_type.dart";
import "../../../library/source_type_icon.dart";
import "source_panel.dart";

/// An added source: what and where it is, and how loading it went. Pressing
/// it edits it; it is removed from its settings.
class RemoteSourceCard extends StatelessWidget {
  const RemoteSourceCard({
    required this.source,
    required this.onEdit,
    this.loading = false,
    this.error,
    super.key,
  });

  final RemoteSourceConfig source;
  final VoidCallback onEdit;

  /// Whether the source's tracks are loading.
  final bool loading;

  /// Why they couldn't be loaded, or null.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final address = switch (source.type) {
      RemoteSourceType.navidrome ||
      RemoteSourceType.jellyfin => "${source.user} · ${source.server}",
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
                SourceTypeIcon(source.type),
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
                        Text(localizations.librarySourceLoading, style: quiet)
                      else if (error != null)
                        Text(
                          localizations.librarySourceFailed(error),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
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
