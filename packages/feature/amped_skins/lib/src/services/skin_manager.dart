import "dart:async";
import "dart:io";
import "dart:math";

import "package:amped_audacious_skin/amped_audacious_skin.dart";
import "package:amped_bamp_skin/amped_bamp_skin.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:path_provider/path_provider.dart";

import "../classes/skin_bundle.dart";
import "../classes/store_skin_storage.dart";
import "../extensions/skin_views.dart";
import "skin_color_themes.dart";

/// A modern or Audacious skin offered to an app that only shows classic and
/// Bamp skins.
final class DesktopOnlySkinException implements Exception {
  const DesktopOnlySkinException();
}

/// A skin that was picked and could not be loaded.
final class SkinLoadException implements Exception {
  const SkinLoadException(this.name);

  final String name;

  @override
  String toString() => "SkinLoadException: $name";
}

/// Owns the installed skins, the active selection, and the loaded [Skin].
///
/// A [ModernSkin] carries the classic base skin that draws the windows the
/// modern skin has no look for. The active skin is persisted across launches
/// and broadcast to the Equalizer/Playlist sub-windows by whoever owns the
/// manager.
class SkinManager extends ArcaneService {
  /// The key the active skin's name is saved under.
  static const activeSkinKey = "amped.active_skin";

  /// The key saying whether each new track puts a random skin on.
  static const randomSkinKey = "amped.random_skin";

  SkinManager._(
    this._registry,
    this._formats,
    this._current,
    this._store, {
    this.classicOnly = false,
  });

  /// Whether only classic and Bamp skins are offered, as on a phone or
  /// tablet, which has no room for the layouts of the others.
  final bool classicOnly;

  /// Whether the installed skin [info] is offered. Only a modern one is ever
  /// left out: what else is installed got past [needsDesktop], whatever
  /// family its manifest records.
  static bool _allowed(SkinInfo info, {required bool classicOnly}) =>
      !classicOnly || !info.modern;

  /// Whether [bytes], from the file [fileName], is a skin that only the
  /// desktop app can show: a modern or an Audacious one. Throws a
  /// [FormatException] when [bytes] is no skin archive at all.
  static Future<bool> needsDesktop(Uint8List bytes, {String? fileName}) async {
    if (WasabiArchive.tryOpen(bytes) != null) return true;
    final contents = await openSkinArchive(
      bytes,
      formats: defaultFormats,
      fileName: fileName,
    );
    return switch (contents.format) {
      SkinFormat.classic || SkinFormat.bamp => false,
      SkinFormat.wasabi => true,
      // A PNG among its bitmaps is enough for a skin to count as Audacious,
      // and classic skins have those too, the bundled one among them. A
      // `.wsz` is a classic skin unless it brings an Audacious layout.
      SkinFormat.audacious =>
        !(fileName?.toLowerCase().endsWith(".wsz") ?? false) ||
            contents.files.containsKey("skin.hints"),
    };
  }

  /// The skin families the app supports, wired up in one place.
  ///
  /// Classic zip skins need no extra setup; Bamp archives are ordinary zips
  /// whose files need converting, and Audacious skins arrive as tarballs.
  static const SkinFormats defaultFormats = SkinFormats(
    decoders: {AudaciousSkinDecoder()},
    converters: {BampSkinFormat(), AudaciousSkinConverter()},
  );

  /// Resolves the directory holding the extracted skins, creating it on first
  /// use. Lives under the app-support folder so imported skins never touch the
  /// original files.
  static Future<Directory> skinsDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory("${support.path}/amped/skins");
  }

  final SkinRegistry _registry;
  final SkinFormats _formats;
  Skin _current;
  final KeyValueStore _store;
  late final SkinColorThemes _colorThemes = SkinColorThemes(_store);
  bool Function(SkinWindow window) _isShaded = (_) => false;

  /// The installed skins, base first, in scan order.
  List<SkinInfo> get skins => [
    for (final info in _registry.skins)
      if (_allowed(info, classicOnly: classicOnly)) info,
  ];

  /// The installed skins by name, as the menus list them.
  List<SkinInfo> get sortedSkins =>
      [...skins]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// The currently selected skin.
  SkinInfo get active => _current.info;

  /// The skin on show: a [ModernSkin] while a modern skin is active, else a
  /// [ClassicSkin].
  Skin get current => _current;

  /// Persists and applies modern skin color themes.
  SkinColorThemes get colorThemes => _colorThemes;

  /// Tells the skins whether the player has a window in windowshade mode.
  void followShades(bool Function(SkinWindow window) isShaded) {
    _isShaded = isShaded;
    _current.followShades(isShaded);
  }

  /// The saved skin a safe start left off, or null.
  SkinInfo? skippedSkin;

  /// The skin to put on at start: the [saved] one, else the [usual] one. A
  /// [safeStart] takes the [base] skin instead, which draws on its own.
  static SkinInfo startingSkin({
    required SkinInfo? saved,
    required SkinInfo usual,
    required SkinInfo base,
    required bool safeStart,
  }) => safeStart ? base : saved ?? usual;

  /// Scans the skins directory and activates the saved skin (defaults to the
  /// first built-in skin). With [safeStart] the base skin is put on instead,
  /// and the saved choice is kept. [classicOnly] offers only the skins a
  /// phone or tablet can show.
  static Future<SkinManager> load({
    required KeyValueStore store,
    bool safeStart = false,
    bool classicOnly = false,
  }) async {
    final skinsDir = await skinsDirectory();
    if (!classicOnly) {
      await _mountClassicPro();
      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks(
          [
            "ClassicPro",
          ],
          await rootBundle.loadString(
            "packages/amped_skins/assets/plugins/ClassicPro-LICENSE.txt",
          ),
        );
      });
    }
    final registry = await SkinRegistry.load(skinsDir);
    final repaired = await registry.migrateFormats(
      (names) => defaultFormats.identifyNames(names, SkinFormat.classic),
    );
    if (repaired > 0) {
      Arcane.log(
        "Recovered the format of installed skins",
        metadata: {"repaired": repaired},
        level: Level.info,
        module: "SkinManager",
      );
    }

    final skins = <String, BuiltInSkin>{
      if (!classicOnly) ...await AmpedModernSkinLoader.loadAssets(),
      ...await AmpedClassicSkinLoader.loadAssets(formats: defaultFormats),
    };

    await _installBuiltIn(registry, skins, defaultFormats);

    final saved = store.getString(activeSkinKey);
    var savedInfo = saved == null ? null : registry.byName(saved);
    if (savedInfo != null && !_allowed(savedInfo, classicOnly: classicOnly)) {
      savedInfo = null;
    }

    SkinInfo? defaultSkin;
    for (final name in skins.keys) {
      defaultSkin = registry.byName(name);
      if (defaultSkin != null) break;
    }
    final wanted = savedInfo ?? defaultSkin ?? registry.skins.first;
    final active = startingSkin(
      saved: savedInfo,
      usual: wanted,
      base: registry.skins.first,
      safeStart: safeStart,
    );
    final current = await _resolveSkin(
      registry: registry,
      formats: defaultFormats,
      active: active,
      store: store,
    );

    final manager = SkinManager._(
      registry,
      defaultFormats,
      current,
      store,
      classicOnly: classicOnly,
    )..skippedSkin = active.name == wanted.name ? null : wanted;
    manager._current.followShades(manager._isShaded);
    return manager;
  }

  /// Hands the ClassicPro plugin (BSD-licensed, bundled with its licence) to
  /// the modern skin engine, which keeps it in memory as an original install's
  /// `Plugins/ClassicPro` for the cPro skins. Nothing is written to disk.
  static Future<void> _mountClassicPro() async {
    try {
      final data = await rootBundle.load(
        "packages/amped_skins/assets/plugins/ClassicPro.zip",
      );
      WasabiSkinData.mountPlugins(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not load the ClassicPro plugin",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "SkinManager",
      );
    }
  }

  /// The skin [active], or null, with the reason logged, when it cannot be
  /// loaded.
  static Future<Skin?> _loadSkin({
    required SkinRegistry registry,
    required SkinFormats formats,
    required SkinInfo active,
    required KeyValueStore store,
  }) async {
    final themes = SkinColorThemes(store);
    try {
      final directory = active.directory;
      final modern = active.modern && directory != null
          ? await WasabiSkinData.load(
              directory,
              name: active.name,
              colorTheme: await themes.savedTheme(active.name),
              customThemes: await themes.savedCustomThemes(
                active.name,
              ),
            )
          : null;
      final base = await registry.loadSkin(active, formats: formats);
      final classic = ClassicSkin(active, base);
      if (modern == null) return classic;
      return ModernSkin(
        active,
        modern,
        classic,
        StoreSkinStorage(store),
      );
    } catch (error) {
      Arcane.log(
        "Could not load the skin",
        metadata: {"skin": active.name, "error": "$error"},
        stackTrace: StackTrace.current,
        level: Level.warning,
        module: "SkinManager",
      );
      return null;
    }
  }

  /// The skin [active], or the base skin when it cannot be loaded: at start
  /// and in a preview something has to be on.
  static Future<Skin> _resolveSkin({
    required SkinRegistry registry,
    required SkinFormats formats,
    required SkinInfo active,
    required KeyValueStore store,
  }) async =>
      await _loadSkin(
        registry: registry,
        formats: formats,
        active: active,
        store: store,
      ) ??
      ClassicSkin(registry.skins.first, await loadBaseSkin(formats: formats));

  Future<void> _reload(SkinInfo active) async => _show(
    await _resolveSkin(
      store: _store,
      registry: _registry,
      formats: _formats,
      active: active,
    ),
  );

  void _show(Skin skin) {
    _current = skin..followShades(_isShaded);
    notifyListeners();
  }

  /// Installs the built-in skins, each again whenever the app ships a
  /// different one. The [BuiltInSkin] carries its own [SkinFormat], so no
  /// guessing from the archive bytes is needed here.
  static Future<void> _installBuiltIn(
    SkinRegistry registry,
    Map<String, BuiltInSkin> skins,
    SkinFormats formats,
  ) async {
    // Built-in skins this app no longer ships (the old Amped skins).
    for (final info in [...registry.skins]) {
      if (info.builtIn && !skins.containsKey(info.name)) {
        try {
          final directory = info.directory;
          if (directory != null && await directory.exists()) {
            await directory.delete(recursive: true);
          }
          registry.forget(info);
        } on Object catch (error) {
          Arcane.log(
            "Could not remove the old built-in skin",
            metadata: {"skin": info.name, "error": "$error"},
            level: Level.warning,
            module: "SkinManager",
          );
        }
      }
    }
    for (final MapEntry(:key, :value) in skins.entries) {
      try {
        final name = key;
        final bytes = value.bytes;
        final format = value.format;
        final version = _archiveVersion(bytes);

        if (registry.builtInVersion(name) == version) continue;

        if (format == SkinFormat.wasabi) {
          final wal = WasabiArchive.tryOpen(bytes);
          if (wal == null) continue;
          await registry.installFolder(
            name,
            wal.extractTo,
            format: SkinFormat.wasabi,
            builtInVersion: version,
          );
          Arcane.log(
            "Installed modern skin",
            metadata: {"skin": name},
            level: Level.info,
            module: "SkinManager",
          );
          continue;
        }

        final contents = await openSkinArchive(
          bytes,
          formats: formats,
          fileName: name,
        );
        if (!isSkinArchive(contents.archive, formats: formats)) continue;
        await registry.installFolder(
          name,
          (target) => extractSkinFiles(
            contents.archive,
            target,
            formats: formats,
          ),
          format: format,
          builtInVersion: version,
        );
        Arcane.log(
          "Installed skin",
          metadata: {"skin": name, "format": format.name},
          level: Level.info,
          module: "SkinManager",
        );
      } on Object catch (error) {
        Arcane.log(
          "Unable to install skin",
          metadata: {"error": "$error"},
          level: Level.warning,
          module: "SkinManager",
        );
      }
    }
  }

  /// An FNV-1a of [bytes], which changes whenever the shipped skin does.
  static String _archiveVersion(Uint8List bytes) {
    int hash = 0x811C9DC5;
    for (final byte in bytes) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    return "${bytes.length}-${hash.toRadixString(16)}";
  }

  /// Keeps [theme] as the color theme of the modern skin [skinName], with the
  /// user's own themes [customs] for it, and puts them on the skin if it is
  /// the one that is on.
  Future<void> saveColorThemes(
    String skinName, {
    required String? theme,
    required List<WasabiGammaSet> customs,
  }) async {
    await _colorThemes.persist(skinName, theme: theme, customs: customs);
    final live = _current.modern?.data;
    if (live == null || live.name != skinName) return;
    final themes = live.colorThemes;
    final keep = {for (final set in customs) set.name};
    for (final set in [...themes.sets]) {
      if (set.custom && !keep.contains(set.name)) {
        await themes.remove(set.name);
      }
    }
    for (final set in customs) {
      themes.add(set.cloneAs(set.name));
    }
    await themes.select(theme);
  }

  /// Loads [info], puts it on and persists the choice. False when it cannot
  /// be loaded: the skin that is on and the saved choice stay as they are.
  Future<bool> apply(SkinInfo info) async {
    if (info.name == _current.info.name) return true;
    final skin = await _loadSkin(
      store: _store,
      registry: _registry,
      formats: _formats,
      active: info,
    );
    if (skin == null) return false;
    await _store.setString(activeSkinKey, info.name);
    _show(skin);
    return true;
  }

  /// Whether each new track puts another skin on.
  bool get randomOnTrack => _store.getBool(randomSkinKey) ?? false;

  Future<void> setRandomOnTrack(bool value) async {
    await _store.setBool(randomSkinKey, value);
    notifyListeners();
  }

  final Random _random = Random();
  String? _track;
  bool _changingAtRandom = false;

  /// Says [location] is playing. When it is a new track and [randomOnTrack]
  /// is on, one of the other installed skins goes on.
  Future<void> trackStarted(String location) async {
    if (location == _track) return;
    _track = location;
    // Skipping faster than skins load leaves the one on its way.
    if (!randomOnTrack || _previewing || _changingAtRandom) return;
    final others = [
      for (final info in skins)
        if (info.name != _current.info.name) info,
    ];
    if (others.isEmpty) return;
    _changingAtRandom = true;
    try {
      await apply(others[_random.nextInt(others.length)]);
    } finally {
      _changingAtRandom = false;
    }
  }

  bool _previewing = false;

  // The skin that was on when a preview began.
  Skin? _beforePreview;

  /// Whether a skin is on only to be looked at: it is not the chosen skin,
  /// and the app starts with the chosen one again.
  bool get isPreviewing => _previewing;

  /// Puts [info] on without choosing it: the saved choice stays, so the app
  /// starts with that skin again. [info] need not be installed.
  Future<void> preview(SkinInfo info) async {
    if (!_previewing) _beforePreview = _current;
    _previewing = true;
    await _reload(info);
  }

  /// Puts the chosen skin back after a [preview].
  Future<void> endPreview() async {
    if (!_previewing) return;
    _previewing = false;
    final before = _beforePreview;
    _beforePreview = null;
    if (before == null) {
      await _reload(_registry.skins.first);
      return;
    }
    _current = before..followShades(_isShaded);
    notifyListeners();
  }

  /// Deletes the imported skin [info]. Removing the active skin switches back
  /// to the bundled base skin first.
  Future<void> remove(SkinInfo info) async {
    if (info.isBundled) return;
    if (info.name == _current.info.name) {
      await apply(_registry.skins.first);
    }
    await _registry.remove(info);
    notifyListeners();
  }

  /// The skins of the last bundle added, when it held more than one, for the
  /// picker to offer. Each bundle puts a new list here.
  ValueListenable<List<SkinInfo>> get addedBundle => _addedBundle;

  final ValueNotifier<List<SkinInfo>> _addedBundle = ValueNotifier(const []);

  @override
  void dispose() {
    _addedBundle.dispose();
    super.dispose();
  }

  /// Imports a skin archive and applies it immediately. An archive that is
  /// a bundle of skin archives has all its skins installed, and the first
  /// one applied.
  ///
  /// Throws a [FormatException] when the archive is not a skin that can be
  /// loaded, nor a bundle with one in it; nothing is installed then. Throws a
  /// [SkinLoadException] when the skin installs and then cannot be put on.
  Future<SkinInfo> importArchive(
    Uint8List bytes, {
    String? name,
    String? fileName,
    Uri? source,
  }) async {
    SkinInfo info;
    try {
      info = await _install(bytes, name: name, fileName: fileName);
    } on FormatException {
      info = await _installBundle(bytes);
    }
    if (source != null) {
      await _store.setString("$_sourceKey${info.name}", "$source");
    }
    if (!await apply(info)) throw SkinLoadException(info.name);
    return info;
  }

  static const String _sourceKey = "amped.skin_source.";

  /// The page the skin [name] was downloaded from, for a report about it;
  /// null when it did not come from the online browser.
  Uri? sourceOf(String name) {
    final source = _store.getString("$_sourceKey$name");
    return source == null ? null : Uri.tryParse(source);
  }

  /// Installs the skins in the bundle [bytes] and returns the first. A skin
  /// that cannot be installed is skipped; a [FormatException] is thrown when
  /// none can.
  Future<SkinInfo> _installBundle(Uint8List bytes) async {
    final installed = <SkinInfo>[];
    var desktopOnly = false;
    for (final skin in skinsInBundle(bytes, formats: _formats)) {
      try {
        installed.add(
          await _install(
            skin.bytes,
            fileName: skin.fileName,
            taken: {for (final info in installed) info.name},
          ),
        );
      } on Object catch (error) {
        desktopOnly = desktopOnly || error is DesktopOnlySkinException;
        Arcane.log(
          "Could not install a skin from the bundle",
          metadata: {"skin": skin.fileName, "error": "$error"},
          level: Level.warning,
          module: "SkinManager",
        );
      }
    }
    if (installed.isEmpty) {
      if (desktopOnly) throw const DesktopOnlySkinException();
      throw const FormatException("Not a skin");
    }
    // Applying the first does not announce the others when it is already on.
    notifyListeners();
    if (installed.length > 1) _addedBundle.value = List.unmodifiable(installed);
    return installed.first;
  }

  /// Installs one skin archive. A modern skin whose own name is [taken] by
  /// another skin of the same bundle is named after its file instead.
  Future<SkinInfo> _install(
    Uint8List bytes, {
    String? name,
    String? fileName,
    Set<String> taken = const {},
  }) async {
    if (classicOnly && await needsDesktop(bytes, fileName: fileName)) {
      throw const DesktopOnlySkinException();
    }
    final wal = WasabiArchive.tryOpen(bytes);
    if (wal == null) {
      return _registry.importArchive(
        bytes,
        name: name,
        fileName: fileName,
        formats: _formats,
      );
    }
    var resolved = _notBuiltIn(
      name ?? wal.displayName ?? _labelFrom(fileName),
    );
    if (taken.contains(resolved)) resolved = _notBuiltIn(_labelFrom(fileName));
    final info = await _registry.installFolder(
      resolved,
      wal.extractTo,
      format: SkinFormat.wasabi,
    );
    // A zip with a skin.xml that is no skin must not stay installed.
    final directory = info.directory;
    try {
      if (directory == null) throw const FormatException("No skin folder");
      await WasabiSkinData.load(directory, name: info.name);
    } on Object catch (error, stackTrace) {
      Arcane.log(
        "Could not load the modern skin",
        metadata: {"skin": info.name, "error": "$error"},
        stackTrace: stackTrace,
        level: Level.warning,
        module: "SkinManager",
      );
      await _registry.remove(info);
      throw const FormatException("Not a skin");
    }
    return info;
  }

  /// [name], or a variant of it when a built-in skin has that name, so an
  /// import never replaces a skin that ships with the app.
  String _notBuiltIn(String name) {
    var candidate = name;
    for (var n = 2; _registry.byName(candidate)?.isBundled ?? false; n++) {
      candidate = "$name ($n)";
    }
    return candidate;
  }

  /// [fileName] without its folders and skin archive suffix.
  static String _labelFrom(String? fileName) => fileName == null
      ? "Imported Skin"
      : skinLabel(fileName.split(RegExp(r"[\\/]")).last);
}
