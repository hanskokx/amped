import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:file_selector_platform_interface/file_selector_platform_interface.dart";
import "package:material_ui/material_ui.dart";

import "mobile_files.dart";

/// Where the user's files are, the ones a computer sees over USB.
/// `flutter_webos_ce` says when that is not `/media/internal`, as in Lunacy.
String webOSMediaFolder(Map<String, String> environment) =>
    environment["FLUTTER_WEBOS_MEDIA"] ?? "/media/internal";

/// The file chooser of the handheld app on webOS, which has none of its own:
/// a page that walks the folders under [root].
class WebOSFileSelector extends FileSelectorPlatform {
  WebOSFileSelector({required this.context, String? root})
    : root = root ?? webOSMediaFolder(Platform.environment);

  /// The screen to ask on, if there is one.
  final BuildContext? Function() context;

  final String root;

  Future<List<String>?> _ask(_Picking picking, [List<XTypeGroup>? groups]) {
    final context = this.context();
    if (context == null) return Future.value();
    return showPlatformDialog<List<String>>(
      context: context,
      builder: (context) => _Browser(
        root: Directory(root),
        picking: picking,
        shows: _filter(groups ?? const []),
      ),
    );
  }

  /// Which files to show for [groups]: those of their extensions, the sounds
  /// the app plays when they ask for audio by type, else all of them.
  static bool Function(String path) _filter(List<XTypeGroup> groups) {
    final extensions = {
      for (final group in groups)
        for (final extension in group.extensions ?? const <String>[])
          extension.toLowerCase(),
    };
    if (extensions.isNotEmpty) {
      return (path) => extensions.contains(Playlist.extensionOf(path));
    }
    final audio = groups.any(
      (group) => group.mimeTypes?.contains("audio/*") ?? false,
    );
    return audio ? isHandheldName : (_) => true;
  }

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final paths = await _ask(_Picking.file, acceptedTypeGroups);
    return paths == null ? null : XFile(paths.single);
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => [
    for (final path
        in await _ask(_Picking.files, acceptedTypeGroups) ?? const <String>[])
      XFile(path),
  ];

  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async => (await _ask(_Picking.folder))?.single;
}

enum _Picking { file, files, folder }

class _Browser extends StatefulWidget {
  const _Browser({
    required this.root,
    required this.picking,
    required this.shows,
  });

  final Directory root;
  final _Picking picking;
  final bool Function(String path) shows;

  @override
  State<_Browser> createState() => _BrowserState();
}

class _BrowserState extends State<_Browser> {
  late Directory _folder = widget.root;
  late List<FileSystemEntity> _entries = _list(_folder);

  /// The paths ticked, in any folder.
  final Set<String> _ticked = {};

  static String _name(FileSystemEntity entity) => entity.path.split("/").last;

  /// The folders, then the files to pick from, each in name order.
  List<FileSystemEntity> _list(Directory folder) {
    try {
      final all =
          [
            for (final entity in folder.listSync())
              if (!_name(entity).startsWith(".")) entity,
          ]..sort(
            (a, b) => _name(a).toLowerCase().compareTo(_name(b).toLowerCase()),
          );
      return [
        ...all.whereType<Directory>(),
        if (widget.picking != _Picking.folder)
          for (final file in all.whereType<File>())
            if (widget.shows(file.path)) file,
      ];
    } on FileSystemException {
      return const [];
    }
  }

  void _show(Directory folder) => setState(() {
    _folder = folder;
    _entries = _list(folder);
  });

  void _done(List<String>? paths) => Navigator.of(context).pop(paths);

  void _tick(String path) => setState(() {
    if (!_ticked.remove(path)) _ticked.add(path);
  });

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final atRoot = _folder.path == widget.root.path;
    // Back, the button's or the system's gesture, goes up before it closes.
    return PopScope(
      canPop: atRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(_folder.parent);
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          automaticallyImplyLeading: false,
          leading: atRoot
              ? null
              : PlatformIconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const PlatformGlyph(Icons.arrow_back),
                  onPressed: () => _show(_folder.parent),
                ),
          title: Text(_name(_folder)),
        ),
        body: ListView.builder(
          itemCount: _entries.length,
          itemBuilder: (context, index) {
            final entry = _entries[index];
            final title = Text(_name(entry));
            if (entry is Directory) {
              return PlatformListTile(
                leading: const PlatformGlyph(Icons.folder),
                title: title,
                onTap: () => _show(entry),
              );
            }
            if (widget.picking == _Picking.file) {
              return PlatformListTile(
                title: title,
                onTap: () => _done([entry.path]),
              );
            }
            return PlatformCheckboxListTile(
              title: title,
              value: _ticked.contains(entry.path),
              onChanged: (_) => _tick(entry.path),
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                onPressed: () => _done(null),
                child: Text(text.cancel),
              ),
              if (widget.picking == _Picking.folder)
                PlatformTextButton(
                  onPressed: () => _done([_folder.path]),
                  child: Text(text.addFolder),
                ),
              if (widget.picking == _Picking.files)
                PlatformTextButton(
                  onPressed: () => _done(_ticked.toList()..sort()),
                  child: Text(text.ok),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
