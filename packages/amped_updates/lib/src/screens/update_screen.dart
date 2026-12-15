import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/updates_bloc.dart";
import "../install_target.dart";
import "../widgets/release_notes_view.dart";

/// Announces the release the updates found, with the notes of every version
/// since the running one, and offers to install it.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({
    required this.onClose,
    required this.onOpenLink,
    super.key,
  });

  /// The window has done its work.
  final VoidCallback onClose;

  /// A web address in the notes was pressed.
  final ValueChanged<Uri> onOpenLink;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return BlocBuilder<UpdatesBloc, UpdatesState>(
      builder: (context, updates) {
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
                Text(_whatNow(localizations, updates)),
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
                      onPressed: () => _website(context),
                      child: Text(localizations.updateWebsite),
                    ),
                  _PrimaryButton(
                    updates: updates,
                    download: download,
                    onWebsite: () => _website(context),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _website(BuildContext context) {
    context.read<UpdatesBloc>().add(const UpdatesWebsiteRequested());
    onClose();
  }

  /// Where the download is, and how to finish installing it.
  String _whatNow(AppLocalizations localizations, UpdatesState updates) {
    final name = updates.file?.uri.pathSegments.last ?? "";
    return switch (updates.target?.kind) {
      InstallKind.macDiskImage => localizations.updateReadyMac(name),
      InstallKind.appImage => localizations.updateReadyAppImage(name),
      _ => localizations.updateReady(name),
    };
  }
}

/// The button that takes the next step: download, install, retry or open.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.updates,
    required this.download,
    required this.onWebsite,
  });

  final UpdatesState updates;
  final UpdateDownload? download;
  final VoidCallback onWebsite;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final bloc = context.read<UpdatesBloc>();
    void install() => bloc.add(const UpdatesInstallRequested());
    final (label, action) = switch (download) {
      null => (localizations.updateDownload, onWebsite),
      UpdateDownload.none => (localizations.updateInstall, install),
      UpdateDownload.running => (localizations.updateInstall, null),
      UpdateDownload.failed => (localizations.updateRetry, install),
      UpdateDownload.done => (
        updates.target?.kind == InstallKind.appImage
            ? localizations.updateShowFile
            : localizations.updateOpenInstaller,
        () => bloc.add(const UpdatesOpenRequested()),
      ),
    };
    return FilledButton(
      autofocus: true,
      onPressed: action,
      child: Text(label),
    );
  }
}
