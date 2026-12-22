import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// The skin's cursors: for a classic skin every pointer it can change, with
/// the file it has for it; for a modern skin its cursor files.
class CursorPanel extends StatefulWidget {
  const CursorPanel({
    required this.controller,
    required this.pickCursor,
    super.key,
  });

  final SkinStudioController controller;
  final Future<(String, Uint8List)?> Function() pickCursor;

  @override
  State<CursorPanel> createState() => _CursorPanelState();
}

class _CursorPanelState extends State<CursorPanel> {
  bool _failed = false;

  SkinStudioController get controller => widget.controller;

  /// Picks a file for the slot [stem], or under its own name in `cursors/`.
  Future<void> _import([String? stem]) async {
    final picked = await widget.pickCursor();
    if (!mounted || picked == null) return;
    final (name, bytes) = picked;
    final base = name.split(RegExp(r"[/\\]")).last;
    final done = controller.importCursor(
      stem ?? "cursors/${base.substring(0, base.lastIndexOf("."))}",
      base,
      bytes,
    );
    setState(() => _failed = !done);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final files = controller.project.files;
    final classic = controller.project.kind == SkinKind.classic;
    // The animated file of a slot is the one the player takes.
    String? fileOf(String name) =>
        files.resolve("${name.substring(0, name.length - 4)}.ani") ??
        files.resolve(name);
    final slots = classic
        ? [for (final name in classicCursorFiles) (name, fileOf(name))]
        : [
            for (final path in files.paths)
              if (SkinStudioController.isCursor(path)) (path, path),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            l10n.skinStudioCursors,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        if (_failed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              l10n.skinStudioCursorUnreadable,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (!classic)
          TextButton(
            onPressed: _import,
            child: Text(l10n.skinStudioImportCursor),
          ),
        if (!classic)
          TextButton(
            onPressed: () {
              var n = 1;
              while (files.resolve("cursors/cursor$n.cur") != null) {
                n++;
              }
              controller.createCursor("cursors/cursor$n.cur");
            },
            child: Text(l10n.skinStudioNewCursor),
          ),
        Expanded(
          child: ListView(
            children: [
              for (final (name, path) in slots)
                ListTile(
                  dense: true,
                  title: Text(path ?? name),
                  subtitle: path == null
                      ? Text(l10n.skinStudioCursorMissing)
                      : null,
                  trailing: classic
                      ? IconButton(
                          tooltip: l10n.skinStudioImportCursor,
                          icon: const Icon(Icons.file_open_outlined, size: 16),
                          onPressed: () =>
                              _import(name.substring(0, name.length - 4)),
                        )
                      : null,
                  onTap: () => path == null
                      ? controller.createCursor(name)
                      : controller.open(path),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
