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

/// Android's folders, by the names webOS has for them, as Lunacy says where
/// they are: `name=path` pairs, `:` between them. Lunacy shows them to webOS's
/// own apps under `/media/internal`, by a hook Flutter programs don't load.
Map<String, String> webOSMappedFolders(Map<String, String> environment) => {
  for (final pair in (environment["LUNACY_PDK_MEDIA"] ?? "").split(":"))
    if (pair.indexOf("=") case final equals when equals > 0)
      pair.substring(0, equals): pair.substring(equals + 1),
};

/// The file chooser of the handheld app on webOS, which has none of its own:
/// a page that walks the folders under [root], and the [mapped] ones.
class WebOSFileSelector extends FileSelectorPlatform {
  WebOSFileSelector({
    required this.context,
    String? root,
    Map<String, String>? mapped,
  }) : root = root ?? webOSMediaFolder(Platform.environment),
       mapped = mapped ?? webOSMappedFolders(Platform.environment);

  /// The screen to ask on, if there is one.
  final BuildContext? Function() context;

  final String root;

  /// Folders from elsewhere to list beside those in [root], by name.
  final Map<String, String> mapped;

  Future<List<String>?> _ask(_Picking picking, [List<XTypeGroup>? groups]) {
    final context = this.context();
    if (context == null) return Future.value();
    return showPlatformDialog<List<String>>(
      context: context,
      builder: (context) => _Browser(
        root: Directory(root),
        mapped: mapped,
        picking: picking,
        shows: _filter(groups ?? const []),
      ),
    );
  }

  /// Which files to show for [groups]: those of their extensions, the sounds
  /// and videos the app plays when they ask for either by type, else all of
  /// them.
  static bool Function(String path) _filter(List<XTypeGroup> groups) {
    final extensions = {
      for (final group in groups)
        for (final extension in group.extensions ?? const <String>[])
          extension.toLowerCase(),
    };
    if (extensions.isNotEmpty) {
      return (path) => extensions.contains(Playlist.extensionOf(path));
    }
    final types = {for (final group in groups) ...?group.mimeTypes};
    final audio = types.contains("audio/*");
    final video = types.contains("video/*");
    if (!audio && !video) return (_) => true;
    return (path) =>
        (audio && isHandheldName(path)) ||
        (video &&
            Playlist.videoExtensions.contains(Playlist.extensionOf(path)));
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
    required this.mapped,
    required this.picking,
    required this.shows,
  });

  final Directory root;
  final Map<String, String> mapped;
  final _Picking picking;
  final bool Function(String path) shows;

  @override
  State<_Browser> createState() => _BrowserState();
}

/// A row of the chooser: a file or folder, and what it is called there.
typedef _Entry = ({FileSystemEntity entity, String name});

class _BrowserState extends State<_Browser> {
  /// The folders opened, from the start to the one shown.
  late final List<_Entry> _trail = [
    (entity: widget.root, name: _name(widget.root)),
  ];
  late List<_Entry> _entries = _list();

  /// The paths ticked, in any folder.
  final Set<String> _ticked = {};

  static String _name(FileSystemEntity entity) => entity.path.split("/").last;

  Directory get _folder => _trail.last.entity as Directory;

  /// The folders, then the files to pick from, each in name order.
  List<_Entry> _list() {
    final own = _contents(_folder);
    final folders = [
      for (final directory in own.whereType<Directory>())
        (entity: directory as FileSystemEntity, name: _name(directory)),
    ];
    if (_trail.length == 1) _addMapped(folders);
    folders.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return [
      ...folders,
      if (widget.picking != _Picking.folder)
        for (final file in own.whereType<File>())
          if (widget.shows(file.path)) (entity: file, name: _name(file)),
    ];
  }

  /// Adds the mapped folders that are there. One takes the place of a folder
  /// of its name with nothing in it; beside one with files, it is told apart.
  void _addMapped(List<_Entry> folders) {
    for (final MapEntry(key: name, value: path) in widget.mapped.entries) {
      final directory = Directory(path);
      if (!directory.existsSync()) continue;
      final same = folders.indexWhere((folder) => folder.name == name);
      final taken =
          same >= 0 && _contents(folders[same].entity as Directory).isNotEmpty;
      if (same >= 0 && !taken) folders.removeAt(same);
      folders.add((
        entity: directory,
        name: taken ? "$name (Android)" : name,
      ));
    }
  }

  /// What is in [folder] but hidden files, in name order.
  static List<FileSystemEntity> _contents(Directory folder) {
    try {
      return [
        for (final entity in folder.listSync())
          if (!_name(entity).startsWith(".")) entity,
      ]..sort(
        (a, b) => _name(a).toLowerCase().compareTo(_name(b).toLowerCase()),
      );
    } on FileSystemException {
      return const [];
    }
  }

  void _open(_Entry folder) => setState(() {
    _trail.add(folder);
    _entries = _list();
  });

  void _back() => setState(() {
    _trail.removeLast();
    _entries = _list();
  });

  void _done(List<String>? paths) => Navigator.of(context).pop(paths);

  void _tick(String path) => setState(() {
    if (!_ticked.remove(path)) _ticked.add(path);
  });

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final atRoot = _trail.length == 1;
    // Back, the button's or the system's gesture, goes up before it closes.
    return PopScope(
      canPop: atRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          automaticallyImplyLeading: false,
          leading: atRoot
              ? null
              : PlatformIconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const PlatformGlyph(Icons.arrow_back),
                  onPressed: _back,
                ),
          title: Text(_trail.last.name),
        ),
        body: ListView.builder(
          itemCount: _entries.length,
          itemBuilder: (context, index) {
            final (:entity, :name) = _entries[index];
            final title = Text(name);
            if (entity is Directory) {
              return PlatformListTile(
                leading: const PlatformGlyph(Icons.folder),
                title: title,
                onTap: () => _open(_entries[index]),
              );
            }
            if (widget.picking == _Picking.file) {
              return PlatformListTile(
                title: title,
                onTap: () => _done([entity.path]),
              );
            }
            return PlatformCheckboxListTile(
              title: title,
              value: _ticked.contains(entity.path),
              onChanged: (_) => _tick(entity.path),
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
