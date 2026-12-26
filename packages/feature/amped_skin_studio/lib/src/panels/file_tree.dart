import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What the files' menu does.
enum FileAction {
  newScript,
  newXml,
  newFile,
  duplicate,
  rename,
  copy,
  paste,
  delete,
}

/// What [FileAction] is asked for: on a file [path], or in a [folder].
typedef FileRequest = void Function(
  FileAction action, {
  String? path,
  String folder,
});

/// The skin's files by folder, a file opening when it is tapped, with a menu
/// on a right click and a button for new files.
class SkinFileTree extends StatelessWidget {
  const SkinFileTree({
    required this.files,
    required this.activePath,
    required this.onOpen,
    required this.onAction,
    required this.scripts,
    required this.canPaste,
    this.onHide,
    super.key,
  });

  /// Puts the list away; no button for it when null.
  final VoidCallback? onHide;

  final SkinFiles files;
  final String? activePath;
  final ValueChanged<String> onOpen;
  final FileRequest onAction;

  /// Whether the skin can have scripts and XML.
  final bool scripts;
  final bool canPaste;

  // The menu for the file [path], or for the folder [folder].
  Future<void> _menu(
    BuildContext context,
    Offset at, {
    String? path,
    String folder = "",
  }) async {
    final l10n = SkinStudioLocalizations.of(context);
    final action = await showStudioMenu<FileAction>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        if (scripts) ...[
          StudioMenuEntry(
            value: FileAction.newScript,
            iconData: Icons.code,
            label: l10n.skinStudioNewScript,
          ),
          StudioMenuEntry(
            value: FileAction.newXml,
            iconData: Icons.data_object,
            label: l10n.skinStudioNewXml,
          ),
        ],
        StudioMenuEntry(
          value: FileAction.newFile,
          iconData: Icons.note_add_outlined,
          label: l10n.skinStudioNewFile,
        ),
        const StudioMenuEntry.separator(),
        if (path != null) ...[
          StudioMenuEntry(
            value: FileAction.duplicate,
            iconData: Icons.control_point_duplicate,
            label: l10n.skinStudioDuplicate,
          ),
          StudioMenuEntry(
            value: FileAction.rename,
            iconData: Icons.edit_outlined,
            label: l10n.skinStudioRename,
          ),
          StudioMenuEntry(
            value: FileAction.copy,
            iconData: Icons.content_copy,
            label: l10n.skinStudioCopyFile,
          ),
        ],
        StudioMenuEntry(
          value: FileAction.paste,
          iconData: Icons.content_paste,
          label: l10n.skinStudioPasteFile,
          enabled: canPaste,
        ),
        if (path != null) ...[
          const StudioMenuEntry.separator(),
          StudioMenuEntry(
            value: FileAction.delete,
            danger: true,
            iconData: Icons.delete_outline,
            label: l10n.skinStudioDelete,
          ),
        ],
      ],
    );
    if (action != null) onAction(action, path: path, folder: folder);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.skinStudioFiles,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (onHide != null)
                PlatformIconButton(
                  tooltip: l10n.skinStudioHideFiles,
                  icon: const PlatformGlyph(Icons.chevron_left, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: onHide,
                ),
              Builder(
                builder: (context) => PlatformIconButton(
                  tooltip: l10n.skinStudioNewFile,
                  icon: const PlatformGlyph(Icons.add, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    final box = context.findRenderObject()! as RenderBox;
                    _menu(
                      context,
                      box.localToGlobal(Offset(0, box.size.height)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onSecondaryTapUp: (d) => _menu(context, d.globalPosition),
            child: ListView(
              children: [
                _FolderEntries(tree: this, folder: "", depth: 0),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FolderEntries extends StatelessWidget {
  const _FolderEntries({
    required this.tree,
    required this.folder,
    required this.depth,
  });

  final SkinFileTree tree;
  final String folder;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final listing = tree.files.list(folder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final name in listing.folders)
          _Folder(
            tree: tree,
            path: folder.isEmpty ? name : "$folder/$name",
            depth: depth,
          ),
        for (final path in listing.files)
          _FileRow(tree: tree, path: path, folder: folder, depth: depth),
      ],
    );
  }
}

class _Folder extends StatelessWidget {
  const _Folder({
    required this.tree,
    required this.path,
    required this.depth,
  });

  final SkinFileTree tree;
  final String path;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return PlatformExpansionTile(
      key: PageStorageKey<String>(path),
      initiallyExpanded: depth == 0,
      dense: true,
      visualDensity: VisualDensity.compact,
      tilePadding: EdgeInsets.only(left: 12.0 + depth * 14),
      shape: const Border(),
      collapsedShape: const Border(),
      leading: const PlatformGlyph(Icons.folder_outlined, size: 18),
      title: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) =>
            tree._menu(context, d.globalPosition, folder: path),
        child: Text(path.split("/").last, overflow: TextOverflow.ellipsis),
      ),
      children: [_FolderEntries(tree: tree, folder: path, depth: depth + 1)],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.tree,
    required this.path,
    required this.folder,
    required this.depth,
  });

  final SkinFileTree tree;
  final String path;
  final String folder;
  final int depth;

  static IconData _icon(String path) =>
      switch (path.substring(path.lastIndexOf(".") + 1).toLowerCase()) {
        "m" => Icons.code,
        "maki" => Icons.memory,
        "xml" => Icons.data_object,
        "bmp" || "png" || "gif" || "jpg" || "jpeg" => Icons.image_outlined,
        "cur" || "ani" => Icons.mouse_outlined,
        "ttf" || "otf" => Icons.text_fields,
        _ => Icons.description_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void act(FileAction action) =>
        tree.onAction(action, path: path, folder: folder);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): () =>
            act(FileAction.rename),
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            act(FileAction.delete),
      },
      child: GestureDetector(
        onSecondaryTapUp: (d) =>
            tree._menu(context, d.globalPosition, path: path, folder: folder),
        child: PlatformInkWell(
          onTap: () => tree.onOpen(path),
          child: Container(
            color: path == tree.activePath
                ? theme.colorScheme.primary.withValues(alpha: 0.14)
                : null,
            padding: EdgeInsets.fromLTRB(12.0 + depth * 14, 5, 8, 5),
            child: Row(
              children: [
                PlatformGlyph(_icon(path), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    path.split("/").last,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
