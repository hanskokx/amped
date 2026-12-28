import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart";
import "package:path/path.dart" as path;

import "art.dart";
import "colors.dart";
import "snapshot.dart";

/// Keeps the home widgets told of what is playing: writes the snapshot and its
/// pictures to [folder], then asks the system to redraw them over the
/// `amped/home_widget` channel, which also brings their commands back.
///
/// Calls take their turn, and none throws.
class HomeWidgetPublisher {
  HomeWidgetPublisher({
    required this.folder,
    required this.fallback,
    required this._style,
    required this._colors,
    this.skin,
    this.channel = const MethodChannel("amped/home_widget"),
  });

  /// Where the snapshot and the pictures are written.
  final Future<Directory> Function() folder;

  /// The picture for what has no cover.
  final Future<Uint8List?> Function() fallback;
  final MethodChannel channel;

  /// Draws the current skin's pieces around a track, for
  /// [HomeWidgetStyle.skin].
  final Future<Map<String, Uint8List>> Function(String title, String artist)?
  skin;

  HomeWidgetStyle _style;
  HomeWidgetColors _colors;
  HomeWidgetPlayState _state = HomeWidgetPlayState.stopped;
  String _title = "";
  String _artist = "";
  String? _cover;
  String? _backdrop;
  Map<String, String> _pieces = const {};

  /// The track [_pieces] were drawn for, or null when they are out of date.
  (String, String)? _drawn;

  bool _loaded = false;
  String? _written;
  Future<void> _turn = Future.value();

  Future<void> setTrack({
    required HomeWidgetPlayState state,
    required String title,
    required String artist,
  }) => _inTurn(() async {
    _state = state;
    _title = title;
    _artist = artist;
    // Nothing playing has no cover.
    if (title.isEmpty) await _draw(null);
  });

  /// The current track's cover (any image format), or null for none.
  Future<void> setCover(Uint8List? bytes) => _inTurn(() => _draw(bytes));

  Future<void> setLook({
    required HomeWidgetStyle style,
    required HomeWidgetColors colors,
  }) => _inTurn(() async {
    _style = style;
    _colors = colors;
    // The skin may have changed.
    _drawn = null;
  });

  /// Starts taking the home widgets' commands, beginning with one that was
  /// waiting for the app to start.
  Future<void> connect(void Function(String command) onCommand) async {
    channel.setMethodCallHandler((call) async {
      final command = call.arguments;
      if (call.method == "command" && command is String) onCommand(command);
    });
    await _turn;
    try {
      final waiting = await channel.invokeMethod<String>("ready");
      if (waiting != null) onCommand(waiting);
    } on Object catch (error) {
      _log("Could not connect the home widgets", error);
    }
  }

  Future<void> _inTurn(Future<void> Function() change) =>
      _turn = _turn.then((_) async {
        try {
          final directory = await folder();
          if (!_loaded) await _load(directory);
          await change();
          await _dress(directory);
          await _write(directory);
        } on Object catch (error) {
          _log("Could not update the home widgets", error);
        }
      });

  /// Takes up where the last run left off.
  Future<void> _load(Directory directory) async {
    await directory.create(recursive: true);
    final file = File(path.join(directory.path, "snapshot.json"));
    if (file.existsSync()) {
      final saved = HomeWidgetSnapshot.tryParse(
        // Bytes that are no text are no snapshot either, not a failure.
        utf8.decode(await file.readAsBytes(), allowMalformed: true),
        style: _style,
        colors: _colors,
      );
      if (saved != null) {
        // Whatever was playing ended with that run.
        _state = saved.state == HomeWidgetPlayState.playing
            ? HomeWidgetPlayState.paused
            : saved.state;
        _title = saved.title;
        _artist = saved.artist;
        _cover = saved.coverPath;
        _backdrop = saved.backdropPath;
        _pieces = saved.skinPaths;
      }
    }
    _loaded = true;
  }

  Future<void> _draw(Uint8List? bytes) async {
    final instead = await fallback();
    if (instead == null) return;
    final art = await renderHomeWidgetArt(bytes, fallback: instead);
    final directory = await folder();
    // Named for what is in them: the system keeps pictures by address.
    final name = _hash(art.cover);
    _cover = await _keep(directory, "cover-", name, art.cover);
    _backdrop = await _keep(directory, "backdrop-", name, art.backdrop);
  }

  /// Keeps the skin's pieces up with the look and the track.
  Future<void> _dress(Directory directory) async {
    final draw = skin;
    if (_style != HomeWidgetStyle.skin || draw == null) {
      _pieces = const {};
      _drawn = null;
      return;
    }
    final track = (_title, _artist);
    if (_drawn == track) return;
    final pieces = await draw(_title, _artist);
    _pieces = {
      for (final MapEntry(key: name, value: bytes) in pieces.entries)
        name: await _keep(directory, "skin_$name-", _hash(bytes), bytes),
    };
    _drawn = track;
  }

  /// Writes a picture, and forgets all but the two newest of its kind: the
  /// system may still be reading the last one.
  Future<String> _keep(
    Directory directory,
    String prefix,
    String name,
    Uint8List bytes,
  ) async {
    final file = File(path.join(directory.path, "$prefix$name.png"));
    await file.writeAsBytes(bytes, flush: true);
    final older = [
      for (final other in directory.listSync().whereType<File>())
        if (path.basename(other.path).startsWith(prefix) &&
            other.path != file.path)
          other,
    ]..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    for (final other in older.skip(1)) {
      await other.delete();
    }
    return file.path;
  }

  Future<void> _write(Directory directory) async {
    final json = jsonEncode(
      HomeWidgetSnapshot(
        state: _state,
        title: _title,
        artist: _artist,
        coverPath: _cover,
        backdropPath: _backdrop,
        skinPaths: _pieces,
        style: _style,
        colors: _colors,
      ).toJson(),
    );
    if (json == _written) return;
    // Whole or not at all: the system reads it at any moment.
    final temporary = File(path.join(directory.path, "snapshot.json.tmp"));
    await temporary.writeAsString(json, flush: true);
    await temporary.rename(path.join(directory.path, "snapshot.json"));
    _written = json;
    try {
      await channel.invokeMethod<void>("update");
    } on MissingPluginException {
      // No home widgets on this platform.
    }
  }

  static String _hash(Uint8List bytes) {
    var hash = 0x811C9DC5;
    for (final byte in bytes) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  void _log(String message, Object error) => Arcane.log(
    message,
    metadata: {"error": "$error"},
    level: Level.warning,
    module: "HomeWidget",
  );
}
