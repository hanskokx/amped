import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The skin's files by folder, a file opening when it is tapped.
class SkinFileTree extends StatelessWidget {
  const SkinFileTree({
    required this.files,
    required this.activePath,
    required this.onOpen,
    super.key,
  });

  final SkinFiles files;
  final String? activePath;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Text(
            l10n.skinStudioFiles,
            style: theme.textTheme.labelLarge,
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              _FolderEntries(
                files: files,
                folder: "",
                depth: 0,
                activePath: activePath,
                onOpen: onOpen,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FolderEntries extends StatelessWidget {
  const _FolderEntries({
    required this.files,
    required this.folder,
    required this.depth,
    required this.activePath,
    required this.onOpen,
  });

  final SkinFiles files;
  final String folder;
  final int depth;
  final String? activePath;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final listing = files.list(folder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final name in listing.folders)
          _Folder(
            name: name,
            depth: depth,
            child: _FolderEntries(
              files: files,
              folder: folder.isEmpty ? name : "$folder/$name",
              depth: depth + 1,
              activePath: activePath,
              onOpen: onOpen,
            ),
          ),
        for (final path in listing.files)
          _FileRow(
            path: path,
            depth: depth,
            selected: path == activePath,
            onTap: () => onOpen(path),
          ),
      ],
    );
  }
}

class _Folder extends StatelessWidget {
  const _Folder({
    required this.name,
    required this.depth,
    required this.child,
  });

  final String name;
  final int depth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      key: PageStorageKey<String>("$depth/$name"),
      initiallyExpanded: depth == 0,
      dense: true,
      visualDensity: VisualDensity.compact,
      tilePadding: EdgeInsets.only(left: 12.0 + depth * 14),
      shape: const Border(),
      collapsedShape: const Border(),
      leading: const Icon(Icons.folder_outlined, size: 18),
      title: Text(name, overflow: TextOverflow.ellipsis),
      children: [child],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.path,
    required this.depth,
    required this.selected,
    required this.onTap,
  });

  final String path;
  final int depth;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        color: selected
            ? theme.colorScheme.primary.withValues(alpha: 0.14)
            : null,
        padding: EdgeInsets.fromLTRB(12.0 + depth * 14, 5, 8, 5),
        child: Row(
          children: [
            const Icon(Icons.description_outlined, size: 16),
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
    );
  }
}
