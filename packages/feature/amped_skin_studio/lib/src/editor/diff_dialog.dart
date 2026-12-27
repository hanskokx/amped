import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "line_diff.dart";

/// Shows how a file differs from the one saved.
Future<void> showDiff(
  BuildContext context, {
  required String title,
  required String body,
  required String close,
  required List<(DiffKind, String)> lines,
}) => showGeneralDialog<void>(
  context: context,
  barrierColor: const Color(0x00000000),
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => StudioBrightness(
    child: StudioDialogBox(
      title: title,
      body: body,
      onCancel: () => Navigator.of(context).pop(),
      content: SizedBox(
        width: 640,
        height: 360,
        child: ListView.builder(
          itemCount: lines.length,
          itemExtent: 18,
          itemBuilder: (context, i) {
            final (kind, text) = lines[i];
            final scheme = Theme.of(context).colorScheme;
            return ColoredBox(
              color: switch (kind) {
                DiffKind.added => context.amped.good.withValues(alpha: 0.2),
                DiffKind.removed => scheme.error.withValues(alpha: 0.2),
                DiffKind.same => const Color(0x00000000),
              },
              child: Text(
                "${switch (kind) {
                  DiffKind.added => "+",
                  DiffKind.removed => "-",
                  DiffKind.same => " ",
                }} $text",
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontFamily: "monospace",
                  fontFamilyFallback: ["Menlo", "Consolas", "Courier New"],
                  fontSize: 12,
                ),
              ),
            );
          },
        ),
      ),
      actions: [
        StudioButton(
          label: close,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  ),
);
