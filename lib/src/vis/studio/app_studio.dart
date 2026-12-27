import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_vis/amped_vis.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart";

import "../../player/player_state.dart";

/// The studio in a window of the app: it edits the app's own presets, keeps
/// each in its file, and follows what the app is playing.
class AppStudioBackend extends StudioBackend {
  AppStudioBackend({
    required this.vis,
    required this.player,
    required this.pickPresetPath,
    required this.openUri,
  });

  final VisHost vis;
  final PlayerState player;

  /// Asks the user for a preset file: its path, or null.
  final Future<String?> Function() pickPresetPath;

  /// Opens a link outside the app.
  final ValueChanged<Uri> openUri;

  final StreamController<StudioFile> _drops = StreamController.broadcast();

  /// Why the latest save failed.
  String? _problem;

  @override
  String? get saveProblem => _problem;

  static bool _wrap = false;

  @override
  StudioFeatures get features => const StudioFeatures(
    tabs: true,
    expandable: false,
    startExpanded: true,
    download: false,
    draftNotice: false,
    saveLabel: "Save",
    presetsLabel: "Presets",
    openLabel: "Open file…",
    soundHint:
        "The demo signal plays on its own. The track is what Amped is playing.",
    dropHint: "A preset (.ampvis) to open in a new tab.",
    dropTitle: "Drop to open",
    trackSettings: true,
    reducedMotionPauses: false,
    soundFiles: false,
  );

  @override
  StudioDocument? initialDocument() => null;

  @override
  List<StudioPresetGroup> get presets {
    final own = <StudioPresetItem>[], builtIn = <StudioPresetItem>[];
    for (final plugin in vis.listedPlugins) {
      (PresetStore.isUserPreset(plugin) ? own : builtIn).add(
        StudioPresetItem(id: plugin.id, name: plugin.description),
      );
    }
    return [
      if (own.isNotEmpty) StudioPresetGroup(own, title: "Your presets"),
      StudioPresetGroup(builtIn, title: own.isEmpty ? null : "Built-in"),
    ];
  }

  @override
  StudioCheck check(StudioPresetItem item, StudioDocument? document) {
    if (document == null || document.link != item.id) return StudioCheck.none;
    return document.unsaved ? StudioCheck.changed : StudioCheck.checked;
  }

  PresetVisPlugin? pluginOf(String id) =>
      vis.plugins.where((p) => p.id == id).firstOrNull;

  /// The item that stands for [plugin].
  static StudioPresetItem itemOf(PresetVisPlugin plugin) =>
      StudioPresetItem(id: plugin.id, name: plugin.description);

  @override
  FutureOr<StudioDocument?> open(StudioPresetItem item) {
    final plugin = pluginOf(item.id);
    return plugin == null ? null : documentOf(plugin);
  }

  /// A document of [plugin]'s code and settings.
  static StudioDocument documentOf(PresetVisPlugin plugin) {
    final config = plugin.saveConfig();
    final values = <String, int>{};
    if (config is Map) {
      for (final control in plugin.preset.controls) {
        final value = config[control.id];
        if (value is int && value != control.initial) {
          values[control.id] = value;
        }
      }
      final title = config[PresetVisPlugin.titleKey];
      if (title is bool && title != plugin.preset.showTitle) {
        values[PresetVisPlugin.titleKey] = title ? 1 : 0;
      }
    }
    final document = StudioDocument(
      source: plugin.preset.source,
      label: "preset.${Preset.extension}",
      link: plugin.id,
      values: values,
    );
    // A user's preset in a file called other than it says keeps that name.
    if (PresetStore.isUserPreset(plugin)) {
      final file = plugin.id.substring("preset.user.".length);
      if (!StudioDocument.sameName(file, plugin.preset.name)) {
        document
          ..file = file
          ..savedFile = file;
      }
    }
    document.label = "${document.stem}.${Preset.extension}";
    return document;
  }

  @override
  FutureOr<StudioDocument?> openFile(StudioFile file) async {
    final source = utf8.decode(await file.read());
    // Saving it adds it to the presets, under the name it has.
    return StudioDocument(
      source: source,
      label: file.name,
      file: file.name,
      values: Map.of(file.values),
    )..savedFile = file.name;
  }

  /// [path] as a file the studio can open.
  static StudioFile fileOf(String path) {
    final file = File(path);
    return StudioFile(
      name: path.split(RegExp(r"[/\\]")).last,
      size: file.lengthSync(),
      path: path,
      read: file.readAsBytes,
    );
  }

  /// A file was dropped on the studio's window.
  void dropped(String path) {
    try {
      _drops.add(fileOf(path));
    } on FileSystemException {
      // Gone again before it was looked at.
    }
  }

  /// The preset a studio link carries, gzipped in `z` or plain in `source`
  /// (URL-safe base64), or null when it carries none that can be read.
  static String? sourceOfLink(Uri link) {
    final plain = link.queryParameters["source"];
    final zipped = link.queryParameters["z"];
    try {
      if (zipped != null) {
        return utf8.decode(
          _unzip(base64Url.decode(base64Url.normalize(zipped))),
        );
      }
      if (plain != null) {
        return utf8.decode(base64Url.decode(base64Url.normalize(plain)));
      }
    } on Object {
      return null;
    }
    return null;
  }

  /// The settings a studio link carries in `c` (URL-safe base64 of a JSON
  /// object of whole numbers), or none that can't be read.
  static Map<String, int> settingsOfLink(Uri link) {
    final code = link.queryParameters["c"];
    if (code == null) return const {};
    try {
      final json = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(code))),
      );
      if (json is Map<String, Object?> &&
          json.values.every((value) => value is int)) {
        return json.cast<String, int>();
      }
    } on Object {
      return const {};
    }
    return const {};
  }

  /// [bytes] unzipped, up to the most a preset can be: any web page can send
  /// a link, and a small one can unpack to gigabytes.
  static List<int> _unzip(List<int> bytes) {
    final out = BytesBuilder(copy: false);
    final sink = gzip.decoder.startChunkedConversion(
      _CappedSink(out, Preset.maxBytes),
    );
    sink
      ..add(bytes)
      ..close();
    return out.takeBytes();
  }

  /// A preset's [source] from outside, such as the website: a tab of its
  /// own, called [name].
  void openSource(
    String name,
    String source, {
    Map<String, int> values = const {},
  }) {
    final bytes = Uint8List.fromList(utf8.encode(source));
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), "").trim();
    _drops.add(
      StudioFile(
        name: "${safe.isEmpty ? "preset" : safe}.${Preset.extension}",
        size: bytes.length,
        values: values,
        read: () async => bytes,
      ),
    );
  }

  @override
  Stream<StudioFile> get drops => _drops.stream;

  @override
  Future<StudioFile?> pickPreset() async {
    final path = await pickPresetPath();
    return path == null ? null : fileOf(path);
  }

  @override
  Future<StudioFile?> pickSound() async => null;

  @override
  bool canSave(StudioDocument document) => true;

  /// The settings of [document] as the preset keeps them.
  static Object? configOf(StudioDocument document) => {
    for (final MapEntry(:key, :value) in document.values.entries)
      key: key == PresetVisPlugin.titleKey ? value != 0 : value,
  };

  @override
  Future<bool> save(StudioDocument document) async {
    final source = document.text;
    final link = document.link;
    final current = link is String ? pluginOf(link) : null;
    try {
      final PresetVisPlugin saved;
      if (current != null && PresetStore.isUserPreset(current)) {
        // Settings left alone here keep what Preferences may have since made
        // them.
        final config = document.settingsChanged
            ? configOf(document)
            : current.saveConfig();
        saved = document.file != null && document.nameChanged
            ? await vis.renamePreset(current, document.stem, source, config)
            : await vis.updatePreset(current, source, config);
      } else {
        saved = await vis.createPreset(
          source,
          configOf(document),
          fileName: document.file == null ? null : document.stem,
        );
      }
      document
        ..link = saved.id
        ..markSaved();
      _problem = null;
      return true;
    } on PresetError catch (error) {
      _problem = "$error";
    } on Object catch (error) {
      _problem = error is FileSystemException ? error.message : "$error";
    }
    return false;
  }

  @override
  AppStudioAudio createAudio() => AppStudioAudio(player);

  @override
  PreviewRenderer createRenderer() => PreviewRenderer.create();

  @override
  void openLink(Uri uri) => openUri(uri);

  @override
  bool get wrapLines => _wrap;

  @override
  set wrapLines(bool value) => _wrap = value;

  @override
  void dispose() {
    unawaited(_drops.close());
  }
}

/// Collects bytes in [out], and throws once there are more than [most].
class _CappedSink implements Sink<List<int>> {
  _CappedSink(this.out, this.most);

  final BytesBuilder out;
  final int most;

  @override
  void add(List<int> data) {
    if (out.length + data.length > most) {
      throw const FormatException("The link unpacks to too much.");
    }
    out.add(data);
  }

  @override
  void close() {}
}

/// The preview's sound: what the app is playing.
class AppStudioAudio extends StudioAudio {
  AppStudioAudio(this.player) {
    // The preview always follows what the app plays.
    use(SoundSource.live);
  }

  final PlayerState player;

  bool get _live => player.playing && !player.paused;

  @override
  bool get canFollowApp => true;

  @override
  (Float32List, Float32List)? liveSamples() =>
      _live ? player.visualizationSamples : null;

  @override
  String? get liveTitle =>
      _live ? player.playlist.currentEntry?.playingTitle : null;

  @override
  int get livePosition => player.playing ? player.elapsedSec : 0;

  @override
  int get liveLength => player.playlist.currentEntry?.duration?.inSeconds ?? 0;
}
