import "dart:ffi";
import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:ffi/ffi.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:path_provider/path_provider.dart";

import "legacy_data.dart";

// Makes playlists, skins and visualizer presets open in amped when
// double-clicked, with the original's document icon. macOS declares this in
// Info.plist; Windows and Linux register at runtime, as the original
// registers its file types (`config_setup_filetypes`).
//
// Each preset extension is a file type of its own, with its own icon files.
// For now all three are copies of the waveform icon. To give one a new icon,
// replace its files:
//   macOS:   macos/Runner/AmpedPreset-<extension>.icns
//   Windows: windows/runner/resources/preset_<extension>.ico
//   Linux:   assets/icons/preset_<extension>_48.png and _256.png
//   iOS:     ios/Runner/DocumentIcons/AmpedPreset-<extension>-64.png and
//            -320.png, each also @2x; the picture alone, as iOS draws the
//            page around it
// Android shows no icons that apps give their file types.
// Then raise [_registrationVersion], so that Windows and Linux take it up.
//
// A skin studio project has the skull icon, and a backup the guitar:
// AmpedGuitar.icns on macOS, guitar.ico beside the Windows ones, guitar_*.png
// in assets/icons, and ios/Runner/DocumentIcons/AmpedBackup-*.png.

/// Bumped when what [registerFileTypes] writes changes.
const int _registrationVersion = 16;

const List<String> _playlistExtensions = ["m3u", "m3u8", "pls"];
const List<String> _skinExtensions = ["wsz", "wal"];

/// The Windows file type of each skin extension, which Explorer lists by name.
@visibleForTesting
const windowsSkinTypes = [
  (extension: "wsz", progId: "Amped.Skin", name: "Amped Classic Skin"),
  (extension: "wal", progId: "Amped.ModernSkin", name: "Amped Modern Skin"),
];

/// Whether [progId] is a skin type Amped registered, which it may write over.
@visibleForTesting
bool isOwnSkinProgId(String progId) =>
    windowsSkinTypes.any((type) => type.progId == progId);
const String _projectExtension = "ampskin";

/// The preset extensions that are file types, what each is called, and the
/// resource ID of its icon in the Windows executable
/// (`windows/runner/resource.h`).
const Map<String, (String, int)> _presetTypes = {
  "ampvis": ("Amped visualizer preset (.ampvis)", 103),
};

/// Preset extensions that earlier versions registered as file types. Amped
/// still loads such files; it no longer claims them from the system.
const List<String> _retiredPresetExtensions = ["avz", "aviz"];

String _presetProgId(String extension) => "Amped.VisualizerPreset.$extension";

String _presetMimeType(String extension) =>
    "application/x-amped-preset-$extension";

/// Where the choice of picture icons for skins is kept (`SkinIcons`).
const String skinIconsKey = "amped.skin_icons";

bool get _skinIconsOn =>
    Injector.instance<KeyValueStore>().getBool(skinIconsKey) ?? true;

/// The folder the running program is in.
String get _bundle => File(Platform.resolvedExecutable).parent.path;

/// Whether this copy can draw skin icons, and so has something to turn off.
/// An AppImage cannot: its thumbnailer is gone with the mount. Nor can a
/// Flatpak, whose thumbnailer the host does not see.
bool get canShowSkinIcons {
  if (kIsWeb) return false;
  if (Platform.isMacOS) return true;
  if (Platform.isWindows) {
    return File("$_bundle\\$_skinPreviewDll").existsSync();
  }
  return Platform.isLinux &&
      !Platform.environment.containsKey("FLATPAK_ID") &&
      linuxLaunchPath(Platform.resolvedExecutable, Platform.environment) ==
          Platform.resolvedExecutable &&
      File("$_bundle/$_linuxThumbnailer").existsSync();
}

/// Makes the file manager draw skin icons, or stop drawing them.
Future<void> applySkinIcons(bool enabled) async {
  if (Platform.isMacOS) {
    final support = await getApplicationSupportDirectory();
    await writeMacSkinIconSetting(support.path, enabled: enabled);
  } else if (Platform.isWindows) {
    _registerSkinThumbnails(enabled: enabled);
    _shChangeNotify(_shcneAssocChanged, 0, nullptr, nullptr);
  } else if (Platform.isLinux) {
    await writeLinuxThumbnailer(
      _linuxDataHome,
      "$_bundle/$_linuxThumbnailer",
      enabled: enabled,
    );
  }
}

/// The Finder extension draws no icon while this file is there
/// (`AmpedSkinImage.m`). [support] is the app's support folder.
@visibleForTesting
Future<void> writeMacSkinIconSetting(
  String support, {
  required bool enabled,
}) async {
  final off = File("$support/amped/previews/no-icons");
  if (!enabled) {
    await off.create(recursive: true);
  } else if (await off.exists()) {
    await off.delete();
  }
}

/// Writes the freedesktop entry that has [thumbnailer] draw skin icons, or
/// removes it. [data] is the user's data folder.
@visibleForTesting
Future<void> writeLinuxThumbnailer(
  String data,
  String thumbnailer, {
  required bool enabled,
}) async {
  final entry = File("$data/thumbnailers/amped.thumbnailer");
  if (!enabled) {
    if (await entry.exists()) await entry.delete();
    return;
  }
  await entry.parent.create(recursive: true);
  final command = '"${thumbnailer.replaceAll('"', r'\"')}"';
  await entry.writeAsString("""
[Thumbnailer Entry]
TryExec=$command
Exec=$command -s %s %i %o
MimeType=${_skinTypes.join(";")};application/zip;
""");
}

/// Registers the file types once per executable location.
Future<void> registerFileTypes() async {
  if (!Platform.isWindows && !Platform.isLinux) return;
  final executable = Platform.isLinux
      ? linuxLaunchPath(Platform.resolvedExecutable, Platform.environment)
      : Platform.resolvedExecutable;
  final marker = "$_registrationVersion $executable";
  final KeyValueStore store = Injector.instance<KeyValueStore>();
  if (store.getString("amped.file_types") == marker) return;
  try {
    if (Platform.isWindows) {
      _registerWindows(executable);
    } else {
      await _registerLinux(executable);
    }
    await store.setString("amped.file_types", marker);
  } on Object catch (error) {
    Arcane.log(
      "Could not register file types",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "FileTypes",
    );
  }
}

// --- Windows -----------------------------------------------------------------

final DynamicLibrary _advapi32 = DynamicLibrary.open("advapi32.dll");
final DynamicLibrary _shell32 = DynamicLibrary.open("shell32.dll");

final int Function(
  Pointer<Void>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  int,
  Pointer<Void>,
  int,
)
_regSetKeyValue = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        Uint32,
        Pointer<Void>,
        Uint32,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        int,
        Pointer<Void>,
        int,
      )
    >("RegSetKeyValueW");

final int Function(
  Pointer<Void>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  int,
  Pointer<Uint32>,
  Pointer<Void>,
  Pointer<Uint32>,
)
_regGetValue = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Void>,
        Pointer<Uint32>,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        int,
        Pointer<Uint32>,
        Pointer<Void>,
        Pointer<Uint32>,
      )
    >("RegGetValueW");

final int Function(Pointer<Void>, Pointer<Utf16>) _regDeleteTree = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Utf16>),
      int Function(Pointer<Void>, Pointer<Utf16>)
    >("RegDeleteTreeW");

final int Function(Pointer<Void>, Pointer<Utf16>, Pointer<Utf16>)
_regDeleteKeyValue = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Utf16>, Pointer<Utf16>),
      int Function(Pointer<Void>, Pointer<Utf16>, Pointer<Utf16>)
    >("RegDeleteKeyValueW");

final void Function(int, int, Pointer<Void>, Pointer<Void>) _shChangeNotify =
    _shell32.lookupFunction<
      Void Function(Int32, Uint32, Pointer<Void>, Pointer<Void>),
      void Function(int, int, Pointer<Void>, Pointer<Void>)
    >("SHChangeNotify");

/// `HKEY_CURRENT_USER`, sign-extended as Windows defines it.
final Pointer<Void> _hkeyCurrentUser = Pointer.fromAddress(
  0x80000001.toSigned(32),
);

/// `HKEY_LOCAL_MACHINE`.
final Pointer<Void> _hkeyLocalMachine = Pointer.fromAddress(
  0x80000002.toSigned(32),
);
const int _regNone = 0;
const int _regSz = 1;
const int _rrfRtRegSz = 0x00000002;
const int _shcneAssocChanged = 0x08000000;
const int _errorFileNotFound = 2;
const String _skinPreviewDll = "amped_skin_preview.dll";
const String _thumbnailProvider = "{BCFF163F-3A50-41F1-BB4A-15B2298A603B}";

/// Gives Explorer the thumbnail provider for each skin extension, or takes it
/// away.
void _registerSkinThumbnails({required bool enabled}) {
  for (final extension in _skinExtensions) {
    final key = ".$extension\\ShellEx\\{e357fccd-a995-4576-b01f-234630154e96}";
    if (enabled) {
      _setValue(key, null, _thumbnailProvider);
    } else if (_defaultValue(key) == _thumbnailProvider) {
      _deleteKey(key);
    }
  }
}

/// Removes [value] (`null`: the default value) of
/// `HKCU\Software\Classes\[key]`, if it is there.
void _deleteValue(String key, String? value) => using((arena) {
  final result = _regDeleteKeyValue(
    _hkeyCurrentUser,
    "Software\\Classes\\$key".toNativeUtf16(allocator: arena),
    value == null ? nullptr : value.toNativeUtf16(allocator: arena),
  );
  if (result != 0 && result != _errorFileNotFound) {
    throw StateError("RegDeleteKeyValue($key) failed: $result");
  }
});

/// Removes `HKCU\Software\Classes\[key]` and what is under it.
void _deleteKey(String key) => using((arena) {
  final result = _regDeleteTree(
    _hkeyCurrentUser,
    "Software\\Classes\\$key".toNativeUtf16(allocator: arena),
  );
  if (result != 0 && result != _errorFileNotFound) {
    throw StateError("RegDeleteTree($key) failed: $result");
  }
});

/// Sets [value] (`null`: the default value) of `HKCU\Software\Classes\[key]`
/// to [data], or to an empty `REG_NONE` value when [data] is `null` (an
/// `OpenWithProgids` entry).
void _setValue(String key, String? value, String? data) =>
    _setUserValue("Software\\Classes\\$key", value, data);

/// Sets [value] of `HKCU\[key]` as [_setValue] does.
void _setUserValue(String key, String? value, String? data) => using((arena) {
  final text = data?.toNativeUtf16(allocator: arena);
  final result = _regSetKeyValue(
    _hkeyCurrentUser,
    key.toNativeUtf16(allocator: arena),
    value == null ? nullptr : value.toNativeUtf16(allocator: arena),
    text == null ? _regNone : _regSz,
    text == null ? nullptr : text.cast(),
    text == null ? 0 : (data!.length + 1) * 2,
  );
  if (result != 0) throw StateError("RegSetKeyValue($key) failed: $result");
});

/// The default value of `Software\Classes\[key]` under [root] (`HKCU` unless
/// given), if any.
String? _defaultValue(String key, [Pointer<Void>? root]) => using((arena) {
  const capacity = 512;
  final buffer = arena<Uint16>(capacity);
  final size = arena<Uint32>()..value = capacity * 2;
  final result = _regGetValue(
    root ?? _hkeyCurrentUser,
    "Software\\Classes\\$key".toNativeUtf16(allocator: arena),
    nullptr,
    _rrfRtRegSz,
    nullptr,
    buffer.cast(),
    size,
  );
  return result == 0 ? buffer.cast<Utf16>().toDartString() : null;
});

/// Whether [progId] is registered: a description or an open command, in
/// either hive. A program that was uninstalled can leave an extension
/// pointing at a program ID that no longer exists, which Explorer shows by
/// name with a blank icon.
bool _progIdExists(String progId) {
  for (final root in [_hkeyCurrentUser, _hkeyLocalMachine]) {
    for (final key in [progId, "$progId\\shell\\open\\command"]) {
      final value = _defaultValue(key, root);
      if (value != null && value.isNotEmpty) return true;
    }
  }
  return false;
}

void _registerWindows(String executable) {
  final exe = '"$executable"';
  // The document icon is resource IDI_DOCUMENT (102) of the executable.
  final icon = "$exe,-102";

  const playlist = "Amped.Playlist";
  _setValue(playlist, null, "Amped playlist file");
  _setValue("$playlist\\DefaultIcon", null, icon);
  _setValue("$playlist\\shell", null, "Play");
  _setValue("$playlist\\shell\\open\\command", null, '$exe "%1"');
  _setValue("$playlist\\shell\\Play", null, "&Play in Amped");
  _setValue("$playlist\\shell\\Play\\command", null, '$exe "%1"');
  _setValue("$playlist\\shell\\Enqueue", null, "&Enqueue in Amped");
  _setValue("$playlist\\shell\\Enqueue\\command", null, '$exe /ADD "%1"');

  for (final (extension: _, progId: skin, :name) in windowsSkinTypes) {
    _setValue(skin, null, name);
    _setValue("$skin\\DefaultIcon", null, icon);
    _setValue("$skin\\shell", null, "Install");
    _setValue("$skin\\shell\\open\\command", null, '$exe "%1"');
    _setValue("$skin\\shell\\Install", null, "&Install in Amped");
    _setValue("$skin\\shell\\Install\\command", null, '$exe "%1"');
  }

  for (final MapEntry(key: extension, value: (name, iconId))
      in _presetTypes.entries) {
    final preset = _presetProgId(extension);
    _setValue(preset, null, name);
    _setValue("$preset\\DefaultIcon", null, "$exe,-$iconId");
    _setValue("$preset\\shell", null, "Add");
    _setValue("$preset\\shell\\open\\command", null, '$exe "%1"');
    _setValue("$preset\\shell\\Add", null, "&Add to Amped");
    _setValue("$preset\\shell\\Add\\command", null, '$exe "%1"');
  }

  // IDI_SKULL (107) of the executable.
  const project = "Amped.SkinProject";
  _setValue(project, null, "Amped skin studio project");
  _setValue("$project\\DefaultIcon", null, "$exe,-107");
  _setValue("$project\\shell", null, "open");
  _setValue("$project\\shell\\open\\command", null, '$exe "%1"');

  // IDI_GUITAR (106) of the executable.
  const backup = "Amped.Backup";
  _setValue(backup, null, "Amped backup");
  _setValue("$backup\\DefaultIcon", null, "$exe,-106");
  _setValue("$backup\\shell", null, "open");
  _setValue("$backup\\shell\\open\\command", null, '$exe "%1"');

  for (final (extensions, progId) in [
    (_playlistExtensions, playlist),
    ([backupExtension], backup),
    for (final type in windowsSkinTypes) ([type.extension], type.progId),
    ([_projectExtension], project),
    for (final extension in _presetTypes.keys)
      ([extension], _presetProgId(extension)),
  ]) {
    for (final extension in extensions) {
      _setValue(".$extension\\OpenWithProgids", progId, null);
      // Claim the type unless another program already has (Windows keeps
      // the user's own choice apart, under UserChoice), or the program that
      // had is gone.
      final current = _defaultValue(".$extension");
      if (current == null ||
          current.isEmpty ||
          current == progId ||
          isOwnSkinProgId(current) ||
          !_progIdExists(current)) {
        _setValue(".$extension", null, progId);
      }
    }
  }
  _retiredPresetExtensions.forEach(_unregisterWindowsPreset);
  _registerSkinPreviews(executable);
  _shChangeNotify(_shcneAssocChanged, 0, nullptr, nullptr);
}

/// Takes back a preset type an earlier version registered, leaving what other
/// programs put under the extension.
void _unregisterWindowsPreset(String extension) {
  final progId = _presetProgId(extension);
  if (_defaultValue(".$extension") == progId) {
    _deleteValue(".$extension", null);
  }
  _deleteValue(".$extension\\OpenWithProgids", progId);
  _deleteKey(progId);
}

/// Registers the Explorer preview handler and thumbnail provider for
/// skins, `amped_skin_preview.dll` next to the executable
/// (`windows/skin_preview`).
void _registerSkinPreviews(String executable) {
  final dll = "${File(executable).parent.path}\\$_skinPreviewDll";
  if (!File(dll).existsSync()) return;
  const previewHandler = "{F0885A9F-81E6-456B-9A0A-CD4927BF4538}";
  const previewHandlerName = "Amped skin preview handler";
  for (final (clsid, name) in [
    (previewHandler, previewHandlerName),
    (_thumbnailProvider, "Amped skin thumbnail provider"),
  ]) {
    _setValue("CLSID\\$clsid", null, name);
    _setValue("CLSID\\$clsid\\InprocServer32", null, dll);
    _setValue("CLSID\\$clsid\\InprocServer32", "ThreadingModel", "Apartment");
  }
  // Preview handlers run in prevhost.exe, the 64-bit one under this AppID.
  _setValue(
    "CLSID\\$previewHandler",
    "AppID",
    "{6d2b5079-2f0b-48dd-ab7f-97cec514d30b}",
  );
  _setValue("CLSID\\$previewHandler", "DisplayName", previewHandlerName);
  _setUserValue(
    "Software\\Microsoft\\Windows\\CurrentVersion\\PreviewHandlers",
    previewHandler,
    previewHandlerName,
  );
  // IPreviewHandler and IThumbnailProvider.
  for (final extension in _skinExtensions) {
    _setValue(
      ".$extension\\ShellEx\\{8895b1c6-b41f-4c1c-a562-0d564250836f}",
      null,
      previewHandler,
    );
  }
  _registerSkinThumbnails(enabled: _skinIconsOn);
}

// --- Linux -------------------------------------------------------------------

/// The desktop entry's name; matches the application ID GTK reports.
const String _desktopId = "com.ampedplayer.amped";

final String _mimeInfo =
    """
<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="$_classicSkinType">
    <comment>Amped Classic Skin</comment>
    <sub-class-of type="application/zip"/>
    <icon name="amped-skin"/>
    <glob pattern="*.wsz"/>
  </mime-type>
  <mime-type type="$_modernSkinType">
    <comment>Amped Modern Skin</comment>
    <sub-class-of type="application/zip"/>
    <icon name="amped-skin"/>
    <glob pattern="*.wal"/>
  </mime-type>
  <mime-type type="$_projectType">
    <comment>Amped skin studio project</comment>
    <sub-class-of type="application/zip"/>
    <icon name="amped-skin-project"/>
    <glob pattern="*.$_projectExtension"/>
  </mime-type>
  <mime-type type="$_backupType">
    <comment>Amped backup</comment>
    <sub-class-of type="application/zip"/>
    <icon name="amped-backup"/>
    <glob pattern="*.$backupExtension"/>
  </mime-type>
  <mime-type type="audio/x-mpegurl">
    <icon name="amped-playlist"/>
    <glob pattern="*.m3u"/>
    <glob pattern="*.m3u8"/>
  </mime-type>
  <mime-type type="audio/x-scpls">
    <icon name="amped-playlist"/>
    <glob pattern="*.pls"/>
  </mime-type>
${_presetTypes.entries.map((type) => """
  <mime-type type="${_presetMimeType(type.key)}">
    <comment>${type.value.$1}</comment>
    <sub-class-of type="text/plain"/>
    <icon name="amped-preset-${type.key}"/>
    <glob pattern="*.${type.key}"/>
  </mime-type>
""").join()}</mime-info>
""";

const List<String> _playlistTypes = [
  "audio/x-mpegurl",
  "application/vnd.apple.mpegurl",
  "audio/x-scpls",
];
const String _classicSkinType = "application/x-amped-skin";
const String _modernSkinType = "application/x-amped-modern-skin";
const List<String> _skinTypes = [_classicSkinType, _modernSkinType];
const String _projectType = "application/x-amped-skin-project";
const String _backupType = "application/x-amped-backup";
final List<String> _presetMimeTypes = [
  for (final extension in _presetTypes.keys) _presetMimeType(extension),
];
const List<String> _audioTypes = [
  "audio/mpeg",
  "audio/x-wav",
  "audio/flac",
  "audio/ogg",
  "audio/x-vorbis+ogg",
  "audio/opus",
  "audio/x-ape",
  "audio/x-musepack",
  "audio/x-wavpack",
  "audio/x-tta",
  "audio/x-speex+ogg",
];
const List<String> _videoTypes = [
  "video/mp4",
  "video/x-matroska",
  "video/webm",
  "video/x-msvideo",
  "video/mpeg",
  "video/quicktime",
  "video/x-ms-wmv",
  "video/x-flv",
  "video/ogg",
];

/// The path that starts Amped again. An AppImage runs from a mount that is
/// gone once it quits, and a desktop entry naming a missing program is hidden
/// from the launcher, so it is the AppImage file itself. `APPIMAGE` is only
/// ours when [executable] is inside its mount: it is also inherited by what
/// another AppImage starts.
String linuxLaunchPath(String executable, Map<String, String> environment) {
  final appImage = environment["APPIMAGE"];
  final mount = environment["APPDIR"];
  if (appImage == null || appImage.isEmpty) return executable;
  if (mount == null || mount.isEmpty) return executable;
  return executable.startsWith("$mount/") ? appImage : executable;
}

/// The user's desktop entry, which takes the place of a package's
/// `linux/com.ampedplayer.amped.desktop`: whatever that one needs to be shown with
/// its icon, this one needs too.
String linuxDesktopEntry(String executable) {
  final quoted = '"${executable.replaceAll('"', r'\"')}"';
  return """
[Desktop Entry]
Type=Application
Name=Amped
GenericName=Media Player
Comment=Crank it up.
Exec=$quoted %F
Icon=$_desktopId
StartupWMClass=$_desktopId
Terminal=false
Categories=AudioVideo;Audio;Video;Player;
MimeType=${[..._playlistTypes, ..._skinTypes, _projectType, _backupType, ..._presetMimeTypes, ..._audioTypes, ..._videoTypes].join(";")};
Actions=Enqueue;

[Desktop Action Enqueue]
Name=Enqueue in Amped
Exec=$quoted /ADD %F
""";
}

const String _linuxThumbnailer = "amped-skin-thumbnailer";

String get _linuxDataHome =>
    Platform.environment["XDG_DATA_HOME"] ??
    "${Platform.environment["HOME"]}/.local/share";

Future<void> _registerLinux(String executable) async {
  final data = _linuxDataHome;

  for (final size in ["48", "256"]) {
    final folder = Directory("$data/icons/hicolor/${size}x$size/mimetypes");
    await folder.create(recursive: true);
    for (final (name, asset) in [
      ("amped-playlist", "document"),
      ("amped-skin", "document"),
      ("amped-skin-project", "skull"),
      ("amped-backup", "guitar"),
      for (final extension in _presetTypes.keys)
        ("amped-preset-$extension", "preset_$extension"),
    ]) {
      final bytes = await rootBundle.load("assets/icons/${asset}_$size.png");
      await File("${folder.path}/$name.png").writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    }
  }

  for (final size in ["48", "256"]) {
    for (final extension in _retiredPresetExtensions) {
      final icon = File(
        "$data/icons/hicolor/${size}x$size/mimetypes/amped-preset-$extension.png",
      );
      if (await icon.exists()) await icon.delete();
    }
  }

  final mime = Directory("$data/mime/packages");
  await mime.create(recursive: true);
  await File("${mime.path}/amped.xml").writeAsString(_mimeInfo);

  // The app's icon, for a copy no package installed one for (an AppImage, or
  // the bundle run where it was unpacked).
  final bundle = File(Platform.resolvedExecutable).parent.path;
  const iconPath = "icons/hicolor/512x512/apps/$_desktopId.png";
  final icon = File("$bundle/share/$iconPath");
  if (await icon.exists()) {
    final target = File("$data/$iconPath");
    await target.parent.create(recursive: true);
    await icon.copy(target.path);
  }

  final applications = Directory("$data/applications");
  await applications.create(recursive: true);
  // The entry and icon written under the old ID would list Amped twice.
  for (final path in [
    "${applications.path}/$legacyAppId.desktop",
    "$data/icons/hicolor/512x512/apps/$legacyAppId.png",
  ]) {
    final old = File(path);
    if (await old.exists()) await old.delete();
  }
  await File(
    "${applications.path}/$_desktopId.desktop",
  ).writeAsString(linuxDesktopEntry(executable));

  Future<String> run(String command, List<String> arguments) async {
    try {
      final result = await Process.run(command, arguments);
      return "${result.stdout}".trim();
    } on ProcessException {
      return ""; // The tool is not installed.
    }
  }

  // Skin thumbnails, from the thumbnailer next to the executable
  // (native/skin_preview/skin_thumbnailer.c).
  // Not from an AppImage: it would be gone with the mount.
  final thumbnailer = File("$bundle/$_linuxThumbnailer");
  if (executable == Platform.resolvedExecutable && await thumbnailer.exists()) {
    await writeLinuxThumbnailer(data, thumbnailer.path, enabled: _skinIconsOn);
  }

  await run("update-mime-database", ["$data/mime"]);
  await run("update-desktop-database", [applications.path]);
  await run("gtk-update-icon-cache", ["-f", "-t", "$data/icons/hicolor"]);
  // Skins and presets are ours; playlists only when nothing else claims them.
  const desktop = "$_desktopId.desktop";
  for (final type in [
    ..._skinTypes,
    _projectType,
    _backupType,
    ..._presetMimeTypes,
  ]) {
    await run("xdg-mime", ["default", desktop, type]);
  }
  for (final type in _playlistTypes) {
    final current = await run("xdg-mime", ["query", "default", type]);
    if (current.isEmpty || current == "$legacyAppId.desktop") {
      await run("xdg-mime", ["default", desktop, type]);
    }
  }
}
