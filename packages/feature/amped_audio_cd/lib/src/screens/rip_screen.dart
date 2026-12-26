import "dart:io";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/rip_bloc.dart";
import "../generated/audio_cd_localizations.dart";
import "../rip/rip_template.dart";
import "../settings/rip_settings.dart";
import "rip_preferences_page.dart";

/// The window that copies a disc to MP3 files: what it makes, where it goes,
/// and how far it is.
class RipScreen extends StatelessWidget {
  const RipScreen({
    required this.title,
    required this.options,
    required this.chooseFolder,
    required this.onClose,
    super.key,
  });

  /// What the disc is called.
  final String title;

  /// How the rip is made.
  final RipOptions options;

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
              Text(l10n.ripFormat(describeFormat(l10n, options))),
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
                  PlatformTextButton(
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
              Expanded(child: _Names(locked: ripping)),
              const SizedBox(height: 8),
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
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  if (ripping)
                    PlatformTextButton(
                      onPressed: () => bloc.add(const RipStopped()),
                      child: Text(l10n.ripStop),
                    )
                  else ...[
                    PlatformTextButton(
                      onPressed: onClose,
                      child: Text(l10n.ripClose),
                    ),
                    PlatformFilledButton(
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

/// The template naming this rip's folders and files, and what it makes of each
/// track.
class _Names extends StatefulWidget {
  const _Names({required this.locked});

  /// Whether the template can no longer be changed: a rip is running.
  final bool locked;

  @override
  State<_Names> createState() => _NamesState();
}

class _NamesState extends State<_Names> {
  late final String _initial;
  (String?, String?)? _planned;
  List<String> _paths = const [];

  @override
  void initState() {
    super.initState();
    final template = context.read<RipBloc>().chosen.template;
    _initial = template == RipSettings.defaultTemplate ? "" : template;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AudioCdLocalizations.of(context);
    final theme = Theme.of(context);
    final bloc = context.watch<RipBloc>();
    // Planned again only when the folder or the template changes: once a rip
    // writes the files, planning anew would number them past themselves.
    final asked = (bloc.state.folder, bloc.state.template);
    if (asked != _planned) {
      _planned = asked;
      _paths = bloc.preview();
    }
    // Scrolled as one, so that no window or message leaves it short of room.
    return SingleChildScrollView(
      // Room for the field's label, which sits on its top edge.
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PreferenceTokenField(
            value: bloc.state.template ?? _initial,
            onChanged: widget.locked
                ? null
                : (template) => bloc.add(RipTemplateChanged(template)),
            legend: ripTokenLegend(l10n),
            presets: ripPatterns(l10n),
            fallback: platformPath(RipSettings.defaultTemplate),
            ending: ".${RipToken.type.placeholder}",
            note: l10n.ripTemplateFolders(Platform.pathSeparator),
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: l10n.ripTemplate,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: platformPath(RipSettings.defaultTemplate),
            ),
          ),
          const SizedBox(height: 8),
          for (final path in _paths)
            Text(path, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
