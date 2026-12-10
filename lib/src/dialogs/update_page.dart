import "dart:async";

import "package:amped/src/dialogs/release_notes.dart";
import "package:amped/src/updates/app_updates.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_update_checker/amped_update_checker.dart";
import "package:material_ui/material_ui.dart";

/// Announces the release [updates] found, with the notes of every version
/// since the running one, and offers to install it.
class UpdatePage extends StatelessWidget {
  const UpdatePage({
    required this.updates,
    required this.onClose,
    required this.onOpenLink,
    super.key,
  });

  final AppUpdates updates;

  /// The window has done its work.
  final VoidCallback onClose;

  /// A web address in the notes was pressed.
  final ValueChanged<Uri> onOpenLink;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final release = updates.release;
        // Null when Amped can't install this release itself.
        final download = updates.asset == null ? null : updates.download;
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                localizations.updateAvailable(release?.version ?? ""),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  // Clear of the scrollbar.
                  padding: const EdgeInsets.only(right: 12),
                  child: ReleaseNotesView(
                    releases: release?.releases ?? const [],
                    onOpenLink: onOpenLink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (download == UpdateDownload.running) ...[
                LinearProgressIndicator(value: updates.progress),
                const SizedBox(height: 8),
                Text(
                  localizations.updateDownloading(
                    (updates.progress * 100).floor(),
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (download == UpdateDownload.done) ...[
                Text(_whatNow(localizations)),
                const SizedBox(height: 12),
              ] else if (download == UpdateDownload.failed) ...[
                Text(
                  localizations.updateFailed,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  TextButton(
                    onPressed: onClose,
                    child: Text(
                      download == UpdateDownload.done
                          ? localizations.close
                          : localizations.updateIgnore,
                    ),
                  ),
                  if (download != null)
                    TextButton(
                      onPressed: _website,
                      child: Text(localizations.updateWebsite),
                    ),
                  _primary(localizations, download),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _website() {
    updates.openWebsite();
    onClose();
  }

  Widget _primary(AppLocalizations localizations, UpdateDownload? download) {
    final (label, action) = switch (download) {
      null => (localizations.updateDownload, _website),
      UpdateDownload.none => (localizations.updateInstall, _install),
      UpdateDownload.running => (localizations.updateInstall, null),
      UpdateDownload.failed => (localizations.updateRetry, _install),
      UpdateDownload.done => (
        updates.target?.kind == InstallKind.appImage
            ? localizations.updateShowFile
            : localizations.updateOpenInstaller,
        () => unawaited(updates.openDownload()),
      ),
    };
    return FilledButton(
      autofocus: true,
      onPressed: action,
      child: Text(label),
    );
  }

  void _install() => unawaited(
    updates.fetch().then((_) => updates.openDownload()),
  );

  /// Where the download is, and how to finish installing it.
  String _whatNow(AppLocalizations localizations) {
    final name = updates.file?.uri.pathSegments.last ?? "";
    return switch (updates.target?.kind) {
      InstallKind.macDiskImage => localizations.updateReadyMac(name),
      InstallKind.appImage => localizations.updateReadyAppImage(name),
      _ => localizations.updateReady(name),
    };
  }
}
