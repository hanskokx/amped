import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/rip_bloc.dart";
import "../generated/audio_cd_localizations.dart";
import "../settings/rip_settings.dart";
import "rip_preferences_page.dart";

/// The window that copies a disc to MP3 files: what it makes, where it goes,
/// and how far it is.
class RipScreen extends StatelessWidget {
  const RipScreen({
    required this.title,
    required this.settings,
    required this.chooseFolder,
    required this.onClose,
    super.key,
  });

  /// What the disc is called.
  final String title;

  /// What the quality is now.
  final RipSettings settings;

  /// Asks the user for a folder; null when they decline.
  final Future<String?> Function() chooseFolder;

  /// The window has done its work.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AudioCdLocalizations.of(context);
    final theme = Theme.of(context);
    return BlocBuilder<RipBloc, RipState>(
      builder: (context, rip) {
        final bloc = context.read<RipBloc>();
        final ripping = rip.phase == RipPhase.ripping;
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: settings,
                builder: (context, _) => Text(
                  l10n.ripFormat(describeQuality(l10n, settings.quality)),
                ),
              ),
              const SizedBox(height: 8),
              Text(l10n.ripNotice, style: theme.textTheme.bodySmall),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(l10n.ripDestination),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rip.folder ?? l10n.ripNoFolder,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: ripping
                        ? null
                        : () async {
                            final folder = await chooseFolder();
                            if (folder != null) {
                              bloc.add(RipFolderChosen(folder));
                            }
                          },
                    child: Text(l10n.ripChooseFolder),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (ripping) ...[
                LinearProgressIndicator(value: rip.overall),
                const SizedBox(height: 8),
                Text(l10n.ripProgress(rip.track, rip.total)),
              ] else if (rip.phase == RipPhase.done)
                Text(
                  rip.failed.isEmpty
                      ? l10n.ripDone(rip.written, rip.outputFolder ?? "")
                      : l10n.ripDoneWithErrors(
                          rip.written,
                          rip.written + rip.failed.length,
                          rip.outputFolder ?? "",
                          rip.failed.join(", "),
                        ),
                )
              else if (rip.phase == RipPhase.stopped)
                Text(l10n.ripStopped)
              else if (rip.phase == RipPhase.folderFailed)
                Text(
                  l10n.ripFolderFailed,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              const Spacer(),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  if (ripping)
                    TextButton(
                      onPressed: () => bloc.add(const RipStopped()),
                      child: Text(l10n.ripStop),
                    )
                  else ...[
                    TextButton(
                      onPressed: onClose,
                      child: Text(l10n.ripClose),
                    ),
                    FilledButton(
                      onPressed: rip.folder == null
                          ? null
                          : () => bloc.add(const RipStarted()),
                      child: Text(l10n.ripStart),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
