import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "source_choice.dart";

/// The kinds of source that can be added, each with what it brings. Two
/// columns when there is room for them.
class SourceTypePicker extends StatelessWidget {
  const SourceTypePicker({
    required this.onPicked,
    this.handheld = false,
    this.first = const [],
    super.key,
  });

  final ValueChanged<RemoteSourceType> onPicked;

  /// Whether it is shown on a phone or tablet.
  final bool handheld;

  /// Choices of its own, listed before the remote kinds.
  final List<Widget> first;

  static const _gap = 8.0;
  static const _twoColumns = 480.0;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final remote = [
          for (final type in RemoteSourceType.values)
            SourceChoice(
              key: ValueKey(type),
              leading: SourceTypeIcon(type),
              title: type.title(localizations),
              description: type.description(localizations, handheld: handheld),
              onTap: () => onPicked(type),
            ),
        ];
        final columns = constraints.maxWidth >= _twoColumns ? 2 : 1;
        // With choices of its own, the two kinds are told apart by a heading
        // each, as the sources are in the list.
        if (first.isEmpty) return _ChoiceGrid(remote, columns);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrefsHeading(
              icon: Icons.folder_outlined,
              text: l10n.libraryLocalSources,
              hint: l10n.libraryLocalSourcesHint,
              section: true,
              spaceAbove: false,
            ),
            const SizedBox(height: 8),
            _ChoiceGrid(first, columns),
            PrefsHeading(
              icon: Icons.cloud_outlined,
              text: l10n.libraryRemoteSources,
              hint: l10n.libraryRemoteSourcesHint,
              section: true,
            ),
            const SizedBox(height: 8),
            _ChoiceGrid(remote, columns),
          ],
        );
      },
    );
  }
}

/// [choices] in rows of [columns], each row as tall as its tallest choice.
class _ChoiceGrid extends StatelessWidget {
  const _ChoiceGrid(this.choices, this.columns);

  final List<Widget> choices;
  final int columns;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var start = 0; start < choices.length; start += columns)
        Padding(
          padding: EdgeInsets.only(
            top: start == 0 ? 0 : SourceTypePicker._gap,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) const SizedBox(width: SourceTypePicker._gap),
                  Expanded(
                    child: start + i < choices.length
                        ? choices[start + i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );
}
