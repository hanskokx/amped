import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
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
  // The cursor file whose users are being picked.
  String? _assigning;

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
          PlatformTextButton(
            onPressed: _import,
            child: Text(l10n.skinStudioImportCursor),
          ),
        if (!classic)
          PlatformTextButton(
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
                if (path != null)
                  _CursorRow(
                    name: name,
                    path: path,
                    classic: classic,
                    assigning: _assigning == path,
                    onImport: () => _import(name.substring(0, name.length - 4)),
                    onAssign: () => setState(
                      () => _assigning = _assigning == path ? null : path,
                    ),
                    onTap: () => controller.open(path),
                  ),
              if (slots.any((slot) => slot.$2 == null))
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
                  child: Text(
                    l10n.skinStudioCursorMissing,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              for (final (name, path) in slots)
                if (path == null)
                  _CursorRow(
                    name: name,
                    path: path,
                    classic: classic,
                    assigning: path != null && _assigning == path,
                    onImport: () => _import(name.substring(0, name.length - 4)),
                    onAssign: () => setState(
                      () => _assigning = _assigning == path ? null : path,
                    ),
                    onTap: () => path == null
                        ? controller.createCursor(name)
                        : controller.open(path),
                  ),
            ],
          ),
        ),
        if (!classic && _assigning != null) ...[
          const PlatformDivider(height: 1),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(l10n.skinStudioUsedBy(_assigning!)),
          ),
          Expanded(
            child: _Targets(controller: controller, path: _assigning!),
          ),
        ],
      ],
    );
  }
}

/// One cursor slot of a classic skin, or one cursor file of a modern one.
class _CursorRow extends StatelessWidget {
  const _CursorRow({
    required this.name,
    required this.path,
    required this.classic,
    required this.assigning,
    required this.onImport,
    required this.onAssign,
    required this.onTap,
  });

  final String name;

  /// The skin's file for it; null when it has none.
  final String? path;
  final bool classic;
  final bool assigning;
  final VoidCallback onImport;
  final VoidCallback onAssign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return PlatformListTile(
      dense: true,
      title: Text(path ?? name),
      trailing: classic
          ? PlatformIconButton(
              tooltip: l10n.skinStudioImportCursor,
              icon: const PlatformGlyph(Icons.upload_file_outlined, size: 16),
              onPressed: onImport,
            )
          : PlatformIconButton(
              tooltip: l10n.skinStudioAssignCursor,
              isSelected: assigning,
              icon: const PlatformGlyph(Icons.ads_click, size: 16),
              onPressed: onAssign,
            ),
      onTap: onTap,
    );
  }
}

/// The elements a cursor can be given to, each with a box to tick.
class _Targets extends StatelessWidget {
  const _Targets({required this.controller, required this.path});

  final SkinStudioController controller;
  final String path;

  @override
  Widget build(BuildContext context) {
    final files = controller.project.files;
    final targets = skinCursorTargets(files);
    final id = skinCursorId(files, path)?.toLowerCase();
    if (targets.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Text(SkinStudioLocalizations.of(context).skinStudioNoTargets),
      );
    }
    return ListView.builder(
      itemCount: targets.length,
      itemBuilder: (context, i) {
        final target = targets[i];
        final used = id != null && target.cursor?.toLowerCase() == id;
        return PlatformCheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: used,
          title: Text(target.id),
          subtitle: Text("${target.tag} · ${target.file}"),
          onChanged: (value) => controller.assignCursor(
            path,
            target,
            use: value ?? false,
          ),
        );
      },
    );
  }
}
