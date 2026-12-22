import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// The skin's cursors: for a classic skin every pointer it can change, with
/// the file it has for it; for a modern skin its cursor files.
class CursorPanel extends StatelessWidget {
  const CursorPanel({required this.controller, super.key});

  final SkinStudioController controller;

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
                  trailing: path == null
                      ? const Icon(Icons.add, size: 16)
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
