import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/updates_bloc.dart";
import "../generated/updates_localizations.dart";
import "../install_target.dart";
import "../widgets/release_notes_view.dart";

/// Announces the release the updates found, with the notes of every version
/// since the running one, and offers to install it.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({
    required this.onClose,
    required this.onOpenLink,
    this.offersCoffee = true,
    super.key,
  });

  /// Whether there is a Buy Me a Coffee button.
  final bool offersCoffee;

  /// The window has done its work.
  final VoidCallback onClose;

  /// A web address in the notes was pressed.
  final ValueChanged<Uri> onOpenLink;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = UpdatesLocalizations.of(context);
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
                l10n.updateAvailable(release?.version ?? ""),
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
                PlatformProgressBar(value: updates.progress),
                const SizedBox(height: 8),
                Text(
                  l10n.updateDownloading(
                    (updates.progress * 100).floor(),
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (download == UpdateDownload.done) ...[
                Text(_whatNow(l10n, updates)),
                const SizedBox(height: 12),
              ] else if (download == UpdateDownload.failed) ...[
                Text(
                  l10n.updateFailed,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  if (offersCoffee) ...[
                    BuyMeACoffeeButton(
                      height: 40,
                      onPressed: () => onOpenLink(buyMeACoffeeUrl),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 8,
                      overflowSpacing: 8,
                      children: [
                        PlatformTextButton(
                          onPressed: onClose,
                          child: Text(
                            download == UpdateDownload.done
                                ? localizations.close
                                : l10n.updateIgnore,
                          ),
                        ),
                        if (download != null)
                          PlatformTextButton(
                            onPressed: () => _website(context),
                            child: Text(l10n.updateWebsite),
                          ),
                        _PrimaryButton(
                          updates: updates,
                          download: download,
                          onWebsite: () => _website(context),
                        ),
                      ],
                    ),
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
  String _whatNow(UpdatesLocalizations l10n, UpdatesState updates) {
    final name = updates.file?.uri.pathSegments.last ?? "";
    return switch (updates.target?.kind) {
      InstallKind.macDiskImage => l10n.updateReadyMac(name),
      InstallKind.appImage => l10n.updateReadyAppImage(name),
      InstallKind.androidApk => l10n.updateReadyAndroid,
      _ => l10n.updateReady(name),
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
    final l10n = UpdatesLocalizations.of(context);
    final bloc = context.read<UpdatesBloc>();
    void install() => bloc.add(const UpdatesInstallRequested());
    final (label, action) = switch (download) {
      null => (l10n.updateDownload, onWebsite),
      UpdateDownload.none => (l10n.updateInstall, install),
      UpdateDownload.running => (l10n.updateInstall, null),
      UpdateDownload.failed => (l10n.updateRetry, install),
      UpdateDownload.done => (
        updates.target?.kind == InstallKind.appImage
            ? l10n.updateShowFile
            : l10n.updateOpenInstaller,
        () => bloc.add(const UpdatesOpenRequested()),
      ),
    };
    return PlatformFilledButton(
      autofocus: true,
      onPressed: action,
      child: Text(label),
    );
  }
}
