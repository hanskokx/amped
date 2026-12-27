import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The [items] whose [label] has the letters of [query] in order, the ones
/// where [name] holds it as typed first, then in the order of the labels.
List<T> matching<T>(
  Iterable<T> items,
  String query, {
  required String Function(T item) label,
  String Function(T item)? name,
}) {
  final wanted = query.toLowerCase();
  bool inOrder(String text) {
    var at = 0;
    for (final letter in wanted.split("")) {
      at = text.indexOf(letter, at) + 1;
      if (at == 0) return false;
    }
    return true;
  }

  final found = [
    for (final item in items)
      if (inOrder(label(item).toLowerCase())) item,
  ];
  int rank(T item) =>
      (name ?? label)(item).toLowerCase().contains(wanted) ? 0 : 1;
  found.sort((a, b) {
    final by = rank(a).compareTo(rank(b));
    return by != 0 ? by : label(a).compareTo(label(b));
  });
  return found;
}

/// The files whose path has the letters of [query] in order, the ones whose
/// name holds it as typed first.
List<String> matchingFiles(Iterable<String> paths, String query) => matching(
  paths,
  query,
  label: (p) => p,
  name: (p) => p.split("/").last,
);

/// A field that opens a file of the skin by typing some of its name.
class QuickOpen extends StatelessWidget {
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
  Widget build(BuildContext context) => QuickPick<String>(
    items: paths,
    label: (p) => p,
    name: (p) => p.split("/").last,
    hint: SkinStudioLocalizations.of(context).skinStudioQuickOpen,
    onPick: onOpen,
    onClose: onClose,
  );
}

/// A field over a list that picks one of [items] by typing some of it: the
/// arrows move, Enter picks and Escape closes.
class QuickPick<T> extends StatefulWidget {
  const QuickPick({
    required this.items,
    required this.label,
    required this.hint,
    required this.onPick,
    required this.onClose,
    this.name,
    this.detail,
    super.key,
  });

  final List<T> items;
  final String Function(T item) label;

  /// The part of the label that ranks a match first; all of it when null.
  final String Function(T item)? name;

  /// Said at the end of an item's line: a key, or where it is.
  final String Function(T item)? detail;
  final String hint;
  final ValueChanged<T> onPick;
  final VoidCallback onClose;

  @override
  State<QuickPick<T>> createState() => _QuickPickState<T>();
}

class _QuickPickState<T> extends State<QuickPick<T>> {
  String _query = "";
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = matching(
      widget.items,
      _query,
      label: widget.label,
      name: widget.name,
    );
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
              child: PlatformTextField(
                autofocus: true,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.hint,
                ),
                onChanged: (text) => setState(() {
                  _query = text;
                  _selected = 0;
                }),
                onEditingComplete: () {
                  if (found.isNotEmpty) widget.onPick(found[_selected]);
                },
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 192),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: found.length,
                itemExtent: 24,
                itemBuilder: (context, i) => PlatformInkWell(
                  onTap: () => widget.onPick(found[i]),
                  child: Container(
                    color: i == _selected
                        ? theme.colorScheme.primary.withValues(alpha: 0.18)
                        : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.label(found[i]),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.detail case final detail?)
                          Text(
                            detail(found[i]),
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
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
