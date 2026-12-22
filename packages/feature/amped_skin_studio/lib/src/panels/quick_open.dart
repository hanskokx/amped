import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The files whose path has the letters of [query] in order, the ones whose
/// name holds it as typed first.
List<String> matchingFiles(Iterable<String> paths, String query) {
  final wanted = query.toLowerCase();
  bool inOrder(String path) {
    var at = 0;
    for (final letter in wanted.split("")) {
      at = path.indexOf(letter, at) + 1;
      if (at == 0) return false;
    }
    return true;
  }

  final found = [
    for (final p in paths)
      if (inOrder(p.toLowerCase())) p,
  ];
  int rank(String path) =>
      path.split("/").last.toLowerCase().contains(wanted) ? 0 : 1;
  found.sort((a, b) {
    final by = rank(a).compareTo(rank(b));
    return by != 0 ? by : a.compareTo(b);
  });
  return found;
}

/// A field that opens a file of the skin by typing some of its name.
class QuickOpen extends StatefulWidget {
  const QuickOpen({
    required this.paths,
    required this.onOpen,
    required this.onClose,
    super.key,
  });

  final List<String> paths;
  final ValueChanged<String> onOpen;
  final VoidCallback onClose;

  @override
  State<QuickOpen> createState() => _QuickOpenState();
}

class _QuickOpenState extends State<QuickOpen> {
  String _query = "";
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final found = matchingFiles(widget.paths, _query);
    void move(int by) {
      if (found.isEmpty) return;
      setState(() => _selected = (_selected + by) % found.length);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => move(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(-1),
      },
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.skinStudioQuickOpen,
                ),
                onChanged: (text) => setState(() {
                  _query = text;
                  _selected = 0;
                }),
                onEditingComplete: () {
                  if (found.isNotEmpty) widget.onOpen(found[_selected]);
                },
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 192),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: found.length,
                itemExtent: 24,
                itemBuilder: (context, i) => InkWell(
                  onTap: () => widget.onOpen(found[i]),
                  child: Container(
                    color: i == _selected
                        ? theme.colorScheme.primary.withValues(alpha: 0.18)
                        : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.centerLeft,
                    child: Text(found[i]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
