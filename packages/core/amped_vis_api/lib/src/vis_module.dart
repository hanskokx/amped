import "dart:typed_data";

import "vis_frame.dart";

/// The picture a module draws into: RGBA pixels (`0xAABBGGRR` words, rows of
/// [width], [height] of them), plus a line of text the host draws over it.
class VisSurface {
  VisSurface(this.width, this.height) : pixels = Uint32List(width * height);

  final int width;
  final int height;
  final Uint32List pixels;

  /// The line of text to draw over the picture, if any.
  String? title;
}

/// What a running module can ask of the player.
abstract interface class VisContext {
  /// The playing song's name ("Artist - Song"), or empty when there is none.
  String get title;

  /// The playback position and the track length, in seconds (0 when
  /// unknown).
  int get positionSeconds;
  int get lengthSeconds;
}

/// One of a module's options, as data the host lays out.
sealed class VisSetting {
  const VisSetting(this.label);

  final String label;
}

/// A slider over whole numbers, with labels at its ends.
class VisSliderSetting extends VisSetting {
  const VisSliderSetting(
    super.label, {
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.minLabel,
    this.maxLabel,
  });

  final int min;
  final int max;
  final int Function() value;
  final void Function(int) onChanged;
  final String? minLabel;
  final String? maxLabel;
}

/// A check box.
class VisToggleSetting extends VisSetting {
  const VisToggleSetting(
    super.label, {
    required this.value,
    required this.onChanged,
  });

  final bool Function() value;
  final void Function(bool) onChanged;
}

/// A drop-down list.
class VisChoiceSetting extends VisSetting {
  const VisChoiceSetting(
    super.label, {
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<String> options;
  final int Function() value;
  final void Function(int) onChanged;
}

/// A color (`0xRRGGBB`): a swatch that opens a color picker, with a button
/// restoring the default.
class VisColorSetting extends VisSetting {
  const VisColorSetting(
    super.label, {
    required this.value,
    required this.onChanged,
    required this.onDefault,
  });

  final int Function() value;
  final void Function(int) onChanged;
  final void Function() onDefault;
}

/// One visualization of a [VisPlugin].
abstract class VisModule {
  String get description;

  /// Its options (empty when it has none).
  List<VisSetting> get settings;

  /// Starts. Returns whether it could.
  bool init(VisContext context);

  /// Draws a frame of [frame] onto [surface].
  void render(VisFrame frame, VisSurface surface);

  /// Stops.
  void quit();
}

/// A set of visualizations that is saved and restored as one.
abstract class VisPlugin {
  /// A stable key for remembering the selection.
  String get id;

  String get description;

  List<VisModule> get modules;

  /// The configuration to keep between runs, as JSON-encodable data.
  Object? saveConfig();

  /// Restores a configuration [saveConfig] returned.
  void loadConfig(Object? config);
}
