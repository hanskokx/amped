import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart";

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
    return LayoutBuilder(
      builder: (context, constraints) {
        final choices = [
          ...first,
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var start = 0; start < choices.length; start += columns)
              Padding(
                padding: EdgeInsets.only(top: start == 0 ? 0 : _gap),
                // Each row is as tall as its tallest choice.
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < columns; i++) ...[
                        if (i > 0) const SizedBox(width: _gap),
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
      },
    );
  }
}
