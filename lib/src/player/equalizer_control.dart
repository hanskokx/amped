import "dart:async";
import "dart:collection";

import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";
import "eq_presets.dart";
import "equalizer.dart";
import "setting_saver.dart";

/// The equalizer's sliders and switches. A change goes to the audio engine
/// (`eq_set`), is saved, and notifies.
class EqualizerControl extends ChangeNotifier {
  /// A neutral equalizer that is off, until [load] restores the one kept in
  /// [store]. It gives AUTO the entries of [playlist] to find a preset for in
  /// [presets].
  EqualizerControl({
    required this._store,
    required this._engine,
    required this.presets,
    required this._playlist,
  }) : _saver = SettingSaver(store: _store, module: _module);

  static const String _module = "EqualizerControl";
  static const String _preampKey = "amped.eq_preamp";
  static const String _bandsKey = "amped.eq_bands";
  static const String _enabledKey = "amped.eq_enabled";
  static const String _autoKey = "amped.eq_auto";

  final KeyValueStore _store;
  final AudioEngine _engine;
  final Playlist _playlist;
  final SettingSaver _saver;

  /// The Equalizer presets, saved in the same store.
  final EqPresets presets;

  int _preamp = Equalizer.neutral;
  final List<int> _bands = List.filled(10, Equalizer.neutral);
  bool _enabled = false;
  bool _auto = false;

  /// The preamp slider: 0 (top, +12 dB) to 63 (bottom, -12 dB), 31 = 0 dB,
  /// as the original's `config_preamp`.
  int get preamp => _preamp;

  /// The 10 band sliders (70 Hz to 16 kHz), in the preamp's scale
  /// (`eq_tab`). A view, which follows later changes.
  late final List<int> bands = UnmodifiableListView(_bands);

  /// Whether the Equalizer is enabled (the ON button; off at first, as
  /// `config_use_eq`).
  bool get enabled => _enabled;

  /// Whether the Equalizer presets auto-load per song (the AUTO button).
  bool get auto => _auto;

  /// Moves the preamp slider to [value], clamped to its scale.
  void setPreamp(int value) {
    final int clamped = value.clamp(0, 63);
    if (clamped == _preamp) return;
    _preamp = clamped;
    _changed("setPreamp");
  }

  /// Moves the slider of band [index] to [value], clamped to its scale. A band
  /// that is not there is ignored.
  void setBand(int index, int value) {
    if (index < 0 || index >= _bands.length) return;
    final int clamped = value.clamp(0, 63);
    if (clamped == _bands[index]) return;
    _bands[index] = clamped;
    _changed("setBand");
  }

  /// Switches the Equalizer on or off.
  void setEnabled(bool value) {
    if (_enabled == value) return;
    Arcane.log(
      "Switching the equalizer",
      level: Level.debug,
      module: _module,
      method: "setEnabled",
      metadata: {"enabled": "$value"},
    );
    _enabled = value;
    _changed("setEnabled");
  }

  /// Switches AUTO on or off. Switching it on loads the current track's preset
  /// right away.
  void setAuto(bool value) {
    if (_auto == value) return;
    Arcane.log(
      "Switching the presets that load per track",
      level: Level.debug,
      module: _module,
      method: "setAuto",
      metadata: {"enabled": "$value"},
    );
    _auto = value;
    _changed("setAuto");
    if (value) unawaited(applyForCurrent());
  }

  /// Applies an EQ preset ([preamp] plus the 10 [bands]).
  void apply(int preamp, List<int> bands) {
    Arcane.log(
      "Applying an equalizer preset",
      level: Level.debug,
      module: _module,
      method: "apply",
    );
    _preamp = preamp.clamp(0, 63);
    for (int i = 0; i < _bands.length && i < bands.length; i++) {
      _bands[i] = bands[i].clamp(0, 63);
    }
    _changed("apply");
  }

  /// Restores the saved EQ settings and hands them to the audio engine.
  void load() {
    _preamp = (_store.getInt(_preampKey) ?? Equalizer.neutral).clamp(0, 63);
    final List<String> saved = _store.getStringList(_bandsKey) ?? const [];
    for (int i = 0; i < _bands.length && i < saved.length; i++) {
      _bands[i] = (int.tryParse(saved[i]) ?? Equalizer.neutral).clamp(0, 63);
    }
    _enabled = _store.getBool(_enabledKey) ?? false;
    _auto = _store.getBool(_autoKey) ?? false;
    _sendToEngine();
    notifyListeners();
  }

  /// The preset AUTO picks for [entry] ([EqPresets.forTrack]), waiting for
  /// its tags when its genre is needed; `null` for streams, which have none.
  /// A source's track (a phone's music library, a server's) has tags, so
  /// its genre picks a preset as a file's does.
  Future<EqPreset?> presetFor(PlaylistEntry entry) async {
    if (!entry.hasTags) return null;
    return presets.forTrack(
      entry.location,
      genres: () async {
        await _playlist.tagsRead(entry);
        return entry.genres;
      },
    );
  }

  /// Applies AUTO's preset for the current entry, when AUTO is still on
  /// and the entry still current once it is known.
  Future<void> applyForCurrent() async {
    final PlaylistEntry? entry = _playlist.currentEntry;
    if (!_auto || entry == null) return;
    final EqPreset? preset = await presetFor(entry);
    if (preset == null || !_auto) return;
    if (!identical(_playlist.currentEntry, entry)) return;
    Arcane.log(
      "Applying the current track's preset",
      level: Level.debug,
      module: _module,
      method: "applyForCurrent",
    );
    apply(preset.preamp, preset.bands);
  }

  /// Sends the settings to the engine, saves them for [method], and notifies.
  void _changed(String method) {
    _sendToEngine();
    _saver.save(_write, method: method);
    notifyListeners();
  }

  void _sendToEngine() =>
      _engine.setEqualizer(enabled: _enabled, preamp: _preamp, bands: _bands);

  Future<void> _write(KeyValueStore store) async {
    await store.setInt(_preampKey, _preamp);
    await store.setStringList(_bandsKey, [
      for (final int band in _bands) "$band",
    ]);
    await store.setBool(_enabledKey, _enabled);
    await store.setBool(_autoKey, _auto);
  }
}
