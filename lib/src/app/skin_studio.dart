import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_project/amped_skin_project_io.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skins/amped_skins.dart" show SkinManager;
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart" show Locale, WidgetsBinding;
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "amped_shell.dart" show ampedChannel;
import "dialog_manager.dart";
import "file_actions.dart";
import "studio_menu_bar.dart";

/// The skin studio: opening its window, the project it edits, and reading and
/// writing that project's files and archives.
class SkinStudio implements SkinStudioHost {
  SkinStudio({
    required this.store,
    required this.files,
    required this.skins,
    required this.dialogs,
    required this._localizations,
    required this._changed,
  });

  @override
  final KeyValueStore store;
  final FileActions files;
  final SkinManager skins;
  final DialogManager dialogs;
  final AppLocalizations Function() _localizations;
  final VoidCallback _changed;

  /// The studio, while its window is open.
  SkinStudioController? controller;

  // Where the project was opened from: an archive file or a folder. A new
  // project has none until it is saved.
  String? _path;

  /// Opens the studio window, or brings it forward. With no skin open it shows
  /// the start page.
  void openWindow() {
    dialogs.open(AmpedDialog.skinStudio);
    _changed();
  }

  @override
  void create(SkinKind kind) {
    unawaited(() async {
      final current = controller;
      if (current != null && !await _settle(current)) return;
      // A new skin is in a project file from the start, so that saving writes
      // to it without asking where.
      final path = await _chooseProject(
        _localizations().skinStudioNewTitle,
        "Skin",
      );
      if (path == null) return;
      final name = path.split(Platform.pathSeparator).last;
      final project = await _newProject(
        kind,
        name.substring(0, name.length - skinStudioFileSuffix.length),
      );
      await File(path).writeAsBytes(SkinStudioFile(project).encode());
      await _remember(path, project);
      _show(project, path);
    }());
  }

  // A modern skin starts as a copy of Amped Modern, to have something to build
  // on; a classic one from the plain starter.
  Future<SkinProject> _newProject(SkinKind kind, String name) async {
    if (kind == SkinKind.classic) return SkinProject.blank(kind, name);
    final data = await rootBundle.load(
      "${AmpedModernSkinLoader.assetFolder}Amped-Modern.wal",
    );
    return SkinProject.startingFrom(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      name,
    );
  }

  // Where the person wants a project file, ending in its suffix; null when
  // they cancel.
  Future<String?> _chooseProject(String title, String name) async {
    final text = _localizations();
    final chosen = await files.dialogs.save(
      title: title,
      formatLabel: text.saveAsTypeLabel,
      name: "$name$skinStudioFileSuffix",
      types: [
        (text.skinStudioProjectFiles, [skinStudioFileSuffix.substring(1)]),
      ],
    );
    final path = chosen?.$1;
    if (path == null) return null;
    return path.toLowerCase().endsWith(skinStudioFileSuffix)
        ? path
        : "$path$skinStudioFileSuffix";
  }

  @override
  Future<List<Uint8List>> pickImages() async {
    final text = _localizations();
    final picked = await files.openPanel(
      text.skinStudioImportTitle,
      types: [
        (text.skinStudioImages, const ["png", "gif"]),
      ],
      multiple: true,
    );
    return [for (final path in picked) await File(path).readAsBytes()];
  }

  @override
  Future<(String, Uint8List)?> pickPicture() async {
    final text = _localizations();
    final picked = await files.openPanel(
      text.skinStudioImportTitle,
      types: [
        (text.skinStudioImages, const ["png", "gif", "bmp", "jpg", "jpeg"]),
      ],
    );
    if (picked.isEmpty) return null;
    final path = picked.first;
    return (path.split(RegExp(r"[/\\]")).last, await File(path).readAsBytes());
  }

  @override
  Future<(String, Uint8List)?> pickCursor() async {
    final text = _localizations();
    final picked = await files.openPanel(
      text.skinStudioImportCursorTitle,
      types: [
        (text.skinStudioCursorFiles, const ["cur", "ani"]),
      ],
      multiple: false,
    );
    final path = picked.firstOrNull;
    if (path == null) return null;
    return (path, await File(path).readAsBytes());
  }

  @override
  Future<List<(String, Uint8List)>> pickFonts() async {
    final text = _localizations();
    final picked = await files.openPanel(
      text.skinStudioImportFontTitle,
      types: [
        (text.skinStudioFontFiles, const ["ttf", "otf"]),
      ],
      multiple: true,
    );
    return [for (final path in picked) (path, await File(path).readAsBytes())];
  }

  /// A file or folder dropped on the studio's window: a font joins the skin,
  /// anything else is opened.
  Future<void> dropped(String path) async {
    final lower = path.toLowerCase();
    if (!skinFontSuffixes.any(lower.endsWith)) {
      await openPath(path);
      return;
    }
    final bytes = await File(path).readAsBytes();
    final current = controller;
    // With no skin open there is nothing to add it to.
    if (current == null) return;
    addSkinFonts(
      current,
      lookupSkinStudioLocalizations(Locale(_localizations().localeName)),
      [(path, bytes)],
    );
  }

  @override
  Future<void> adopt(SkinProject project) async {
    final current = controller;
    if (current != null && !await _settle(current)) return;
    _show(project, null, unsaved: true);
  }

  @override
  Future<String?> open() async {
    final current = controller;
    if (current != null && !await _settle(current)) return null;
    final text = _localizations();
    final picked = await files.openPanel(
      text.skinStudioOpenTitle,
      types: [
        (text.skinStudioSkinFiles, const ["ampskin", "wsz", "wal", "zip"]),
      ],
      multiple: false,
    );
    final path = picked.firstOrNull;
    return path == null ? null : _load(path);
  }

  @override
  Future<String?> openFolder() async {
    final picked = await files.openPanel(
      _localizations().skinStudioOpenTitle,
      folders: true,
      multiple: false,
    );
    final path = picked.firstOrNull;
    return path == null ? null : openPath(path);
  }

  /// Also takes an archive or folder dropped on the studio's window.
  @override
  Future<String?> openPath(String path) async {
    final current = controller;
    if (current != null && !await _settle(current)) return null;
    return _load(path);
  }

  @override
  Future<bool> isThere(String path) async {
    try {
      final type = await FileSystemEntity.type(path);
      return type != FileSystemEntityType.notFound;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<void> close() async {
    final current = controller;
    if (current == null || !await _settle(current)) return;
    end();
    _changed();
  }

  /// Opens the project file at [path] that the system handed over, bringing
  /// the studio's window up.
  Future<void> openProject(String path) async {
    openWindow();
    await openPath(path);
  }

  // The name of the skin at [path] when it could not be opened, else null.
  Future<String?> _load(String path) async {
    final name = path.split(Platform.pathSeparator).last;
    try {
      final (result, saved) = await _read(path, name);
      if (result case SkinOpened(:final project)) {
        _show(project, path, restore: saved);
        await _remember(path, project);
        return null;
      }
    } on FileSystemException {
      // Gone, or not to be read: said below.
    }
    controller?.log(
      _localizations().skinStudioOpenFailed(name),
      ConsoleSeverity.error,
    );
    return name;
  }

  Future<(SkinOpen?, SkinStudioFile?)> _read(String path, String name) async {
    SkinOpen? result;
    SkinStudioFile? saved;
    if (_isProject(path)) {
      saved = SkinStudioFile.decode(await File(path).readAsBytes());
      if (saved != null) result = SkinOpened(saved.project);
    } else if (FileSystemEntity.isDirectorySync(path)) {
      // A folder far larger than any skin is not read into memory.
      final count = await Directory(path)
          .list(recursive: true, followLinks: false)
          .where((e) => e is File)
          .take(maxSkinFiles + 1)
          .length;
      if (count <= maxSkinFiles) {
        result = SkinOpened(readSkinFolder(Directory(path)));
      }
    } else {
      result = SkinProject.openArchive(
        await File(path).readAsBytes(),
        fallbackName: name,
      );
    }
    return (result, saved);
  }

  Future<void> _remember(String path, SkinProject project) =>
      RecentSkins(store).add(RecentSkin(path: path, kind: project.kind));

  void _show(
    SkinProject project,
    String? path, {
    bool unsaved = false,
    SkinStudioFile? restore,
  }) {
    final old = controller;
    if (skins.isPreviewing) unawaited(stopPreview());
    unawaited(stopScripts());
    _path = path;
    controller = SkinStudioController(
      project,
      unsaved: unsaved,
      restore: restore,
      // A finished skin read as it is counts as exported.
      exported: path != null && !_isProject(path) ? project.fingerprint : null,
    )..openStartingView();
    _dispose(old);
    dialogs.open(AmpedDialog.skinStudio);
    _changed();
  }

  Directory? _previewFolder;

  // One preview at a time: each writes over the folder of the one before.
  Future<void> _previews = Future.value();

  @override
  Future<void> preview(
    SkinProject project, {
    void Function(String folder)? onFolder,
  }) => _previews = _previews
      .catchError((_) {})
      .then((_) => _preview(project, onFolder));

  Future<void> _preview(
    SkinProject project,
    void Function(String folder)? onFolder,
  ) async {
    await _removePreviewFolder();
    final folder = _previewFolder = await _writeFolder(project);
    onFolder?.call(folder.path);
    await skins.preview(
      SkinInfo(
        name: "${project.name} (${_localizations().skinStudioPreviewSuffix})",
        directory: folder,
        format: project.kind == SkinKind.classic
            ? SkinFormat.classic
            : SkinFormat.wasabi,
      ),
    );
  }

  @override
  Future<SkinRender?> render(SkinProject project) async {
    final folder = await _writeFolder(project);
    return SkinRender(
      WasabiSkinPreviewController(
        directory: folder,
        name: project.name,
        title: _localizations().skinStudioPreviewSuffix,
        settings: () async => (null, const <WasabiGammaSet>[]),
      ),
      onDispose: () async {
        if (folder.existsSync()) await folder.delete(recursive: true);
      },
    );
  }

  // The files of [project] in a new temporary folder.
  Future<Directory> _writeFolder(SkinProject project) async {
    final folder = await Directory.systemTemp.createTemp("amped-skin-preview");
    for (final path in project.files.paths) {
      final file = File("${folder.path}/$path");
      await file.parent.create(recursive: true);
      await file.writeAsBytes(project.files.read(path)!);
    }
    return folder;
  }

  WasabiScriptRuntime? _script;
  Directory? _scriptFolder;

  @override
  Future<void> runScripts(
    SkinProject project, {
    void Function(String folder)? onFolder,
  }) async {
    await stopScripts();
    final folder = _scriptFolder = await _writeFolder(project);
    onFolder?.call(folder.path);
    final skin = await WasabiSkinData.load(folder, name: project.name);
    // Stopped, or run again, while the skin was being read.
    if (_scriptFolder != folder) return;
    _script = WasabiScriptRuntime(
      skin: skin,
      host: WasabiPreviewHost(title: project.name),
    )..start();
  }

  @override
  Future<void> stopScripts() async {
    final folder = _scriptFolder;
    _script?.dispose();
    _script = null;
    _scriptFolder = null;
    if (folder != null && folder.existsSync()) {
      await folder.delete(recursive: true);
    }
  }

  @override
  Future<void> stopPreview() async {
    await skins.endPreview();
    await _removePreviewFolder();
  }

  Future<void> _removePreviewFolder() async {
    final folder = _previewFolder;
    _previewFolder = null;
    if (folder != null && folder.existsSync()) {
      await folder.delete(recursive: true);
    }
  }

  /// The studio's menus, where the system has a menu bar of its own.
  late final StudioMenuBar menuBar = StudioMenuBar(
    channel: ampedChannel,
    isFront: () => isFront,
  );
  bool _watchingFront = false;

  @override
  bool get isFront =>
      dialogs.windows[AmpedDialog.skinStudio]?.isActivated ?? false;

  @override
  bool get hasSystemMenus => Platform.isMacOS;

  @override
  void showMenus(List<MenuStripMenu>? menus) {
    _watchFront(menus != null);
    menuBar.show(menus);
  }

  // Which window is the active one is only asked about while there are menus.
  void _watchFront(bool watch) {
    if (watch == _watchingFront) return;
    _watchingFront = watch;
    if (watch) {
      NativeScreen.activationChanges.addListener(menuBar.frontChanged);
    } else {
      NativeScreen.activationChanges.removeListener(menuBar.frontChanged);
    }
  }

  @override
  Future<bool> save(SkinStudioFile file) async {
    var path = _path;
    // A skin that was opened is left as it is: saving makes a project file.
    if (path == null || !_isProject(path)) {
      final chosen = await _chooseProject(
        _localizations().skinStudioSaveTitle,
        file.project.name,
      );
      if (chosen == null) return false;
      path = _path = chosen;
    }
    await File(path).writeAsBytes(file.encode());
    await _remember(path, file.project);
    return true;
  }

  static bool _isProject(String path) =>
      path.toLowerCase().endsWith(skinStudioFileSuffix) &&
      !FileSystemEntity.isDirectorySync(path);

  @override
  Future<bool> export(Uint8List bytes, String fileName) async {
    final text = _localizations();
    final chosen = await files.dialogs.save(
      title: text.skinStudioExportTitle,
      formatLabel: text.saveAsTypeLabel,
      name: fileName,
      types: [
        (text.skinStudioSkinFiles, [fileName.split(".").last]),
      ],
    );
    if (chosen == null) return false;
    await File(chosen.$1).writeAsBytes(bytes);
    return true;
  }

  @override
  Future<void> keep(SkinStudioFile file) async {
    final path = _path;
    if (path != null && _isProject(path)) {
      await File(path).writeAsBytes(file.encode());
    }
  }

  /// The studio's window is gone: its project goes with it.
  void end() {
    final current = controller;
    controller = null;
    _path = null;
    if (_watchingFront) showMenus(null);
    if (skins.isPreviewing) unawaited(stopPreview());
    unawaited(stopScripts());
    _dispose(current);
  }

  void _dispose(SkinStudioController? current) {
    if (current == null) return;
    // Its page is on screen until the next frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => current.dispose())
      ..scheduleFrame();
  }

  /// Whether there are changes that are not saved.
  bool get hasUnsaved => controller?.hasUnsavedChanges ?? false;

  /// Asks what to do with them; false when the person cancels.
  Future<bool> confirmLeaving() async {
    final current = controller;
    return current == null || await _settle(current);
  }

  /// Whether the studio's window may close now: it stays while it asks about
  /// changes that are not saved, and closes once they are answered.
  bool mayClose() {
    final current = controller;
    if (current == null || !current.hasUnsavedChanges) return true;
    unawaited(() async {
      if (await _settle(current)) dialogs.close(AmpedDialog.skinStudio);
    }());
    return false;
  }

  /// Asks what to do with the changes that are not saved, and saves them when
  /// told to. False when the person cancels or the save is cancelled.
  Future<bool> _settle(SkinStudioController current) async {
    if (!current.hasUnsavedChanges) return true;
    switch (await current.askToLeave()) {
      case LeaveAnswer.cancel:
        return false;
      case LeaveAnswer.discard:
        return true;
      case LeaveAnswer.save:
        if (!await save(current.snapshot())) return false;
        current.markSaved();
        return true;
    }
  }
}
