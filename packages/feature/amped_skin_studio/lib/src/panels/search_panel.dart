import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";
import "file_dialogs.dart";

/// Finds text in every file of the skin, and replaces it in all of them.
class SearchPanel extends StatefulWidget {
  const SearchPanel({required this.controller, super.key});

  final SkinStudioController controller;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  SkinStudioController get _c => widget.controller;

  late final TextEditingController _query = TextEditingController(
    text: _c.searchQuery,
  );
  late final TextEditingController _by = TextEditingController(
    text: _c.searchReplacement,
  );

  @override
  void dispose() {
    _query.dispose();
    _by.dispose();
    super.dispose();
  }

  // Changes to many files cannot be undone as one, so they are asked about.
  Future<void> _replaceAll(int count, int files) async {
    final l10n = SkinStudioLocalizations.of(context);
    final go = await askToConfirm(
      context,
      title: l10n.skinStudioReplaceAll,
      body: l10n.skinStudioReplaceInFilesAsk(count, files),
      confirm: l10n.skinStudioReplaceAll,
      cancel: l10n.skinStudioCancel,
    );
    if (!go || !mounted) return;
    setState(
      () => _c.replaceInFiles(
        _c.searchQuery,
        _by.text,
        _c.searchMatchCase,
        regex: _c.searchRegex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final found = _c.search(
      _c.searchQuery,
      matchCase: _c.searchMatchCase,
      regex: _c.searchRegex,
    );
    final broken =
        _c.searchRegex &&
        _c.searchQuery.isNotEmpty &&
        searchPattern(_c.searchQuery, regex: true) == null;
    final files = {for (final at in found) at.path}.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: PlatformTextField(
                  key: const ValueKey("searchFiles"),
                  controller: _query,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.skinStudioSearchInFiles,
                  ),
                  onChanged: (text) => setState(() => _c.searchQuery = text),
                ),
              ),
              PlatformIconButton(
                tooltip: l10n.skinStudioMatchCase,
                isSelected: _c.searchMatchCase,
                iconSize: 16,
                icon: const PlatformGlyph(Icons.text_fields),
                onPressed: () => setState(
                  () => _c.searchMatchCase = !_c.searchMatchCase,
                ),
              ),
              PlatformIconButton(
                tooltip: l10n.skinStudioUseRegex,
                isSelected: _c.searchRegex,
                iconSize: 16,
                // The sign every editor gives it.
                icon: const PlatformGlyph(Icons.emergency),
                onPressed: () => setState(
                  () => _c.searchRegex = !_c.searchRegex,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PlatformTextField(
                  key: const ValueKey("replaceFiles"),
                  controller: _by,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.skinStudioReplaceWith,
                  ),
                  onChanged: (text) => _c.searchReplacement = text,
                ),
              ),
              PlatformTextButton(
                onPressed: found.isEmpty
                    ? null
                    : () => _replaceAll(found.length, files),
                child: Text(l10n.skinStudioReplaceAll),
              ),
            ],
          ),
        ),
        if (_c.searchQuery.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(
              broken
                  ? l10n.skinStudioBadRegex
                  : l10n.skinStudioSearchCount(found.length, files),
              style: theme.textTheme.labelSmall,
            ),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: found.length,
            itemExtent: 22,
            itemBuilder: (context, i) {
              final at = found[i];
              return PlatformInkWell(
                onTap: () => _c.revealAt(at.path, at.line, at.column),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "${l10n.skinStudioProblemPlace(at.path.split("/").last, at.line)}  ${at.text}",
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
