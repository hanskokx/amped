import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "../screens/source_form.dart";
import "source_panel.dart";

/// The folder of a share: its path, which can be typed, the way up, and the
/// folders in it to open.
class ShareFolderBrowser extends StatelessWidget {
  const ShareFolderBrowser({
    required this.controller,
    required this.hint,
    required this.path,
    required this.folders,
    required this.busy,
    required this.onOpen,
    required this.onSubmit,
    this.problem,
    super.key,
  });

  /// The path as typed.
  final TextEditingController controller;
  final String hint;

  /// The folder listed, a name per level.
  final List<String> path;

  /// The folders in [path]; null when there is no list.
  final List<String>? folders;
  final bool busy;

  /// Asks for the folder at a path to be listed.
  final ValueChanged<List<String>> onOpen;

  /// The typed path was entered.
  final VoidCallback onSubmit;

  /// What went wrong, shown between the path and the list.
  final Widget? problem;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final folders = this.folders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.shareFolderHint, style: theme.textTheme.bodySmall),
        sourceGap,
        Row(
          children: [
            PlatformIconButton(
              key: const ValueKey("share-folder-up"),
              icon: const PlatformGlyph(Icons.arrow_upward),
              tooltip: l10n.shareFolderUp,
              onPressed: busy || path.isEmpty
                  ? null
                  : () => onOpen(path.sublist(0, path.length - 1)),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: PlatformFormBox(
                rows: [
                  PlatformFormRow(
                    l10n.shareFolderPath,
                    PlatformTextField(
                      key: const ValueKey("share-path"),
                      controller: controller,
                      enabled: !busy,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      decoration: sourceDecoration(hint: hint),
                      onSubmitted: (_) => onSubmit(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (problem case final problem?) ...[sourceGap, problem],
        if (folders != null) ...[
          sourceGap,
          if (folders.isEmpty)
            SourceNote(Icons.folder_off_outlined, l10n.shareNoFolders)
          else
            SourcePanel(
              child: Column(
                children: [
                  for (final folder in folders)
                    PlatformListTile(
                      leading: const PlatformGlyph(Icons.folder_outlined),
                      title: Text(folder),
                      trailing: const PlatformGlyph(Icons.chevron_right),
                      enabled: !busy,
                      onTap: () => onOpen([...path, folder]),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
