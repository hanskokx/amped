import "dart:typed_data";

import "vis_frame.dart";

/// The picture a module draws into: RGBA pixels (`0xAABBGGRR` words, rows of
/// [width], [height] of them), plus a line of text the host draws over it.
class VisSurface {
  /// A black, transparent surface of [width] by [height] pixels.
  VisSurface(this.width, this.height) : pixels = Uint32List(width * height);

  /// The pixels in a row.
  final int width;

  /// The rows.
  final int height;

  /// The picture, row by row from the top.
  final Uint32List pixels;

  /// The line of text to draw over the picture, if any.
  String? title;
}

/// What a running module can ask of the player.
abstract interface class VisContext {
  /// The playing song's name ("Artist - Song"), or empty when there is none.
  String get title;

  /// How far into the track playback is, in seconds (0 when unknown).
  int get positionSeconds;

  /// The track's length, in seconds (0 when unknown).
  int get lengthSeconds;
}

/// One of a module's options, as data the host lays out.
sealed class VisSetting {
  /// An option shown as [label].
  const VisSetting(this.label);

  /// The option's name, as the host shows it.
  final String label;
}

/// A slider over whole numbers, with labels at its ends.
class VisSliderSetting extends VisSetting {
  /// A slider from [min] to [max].
  const VisSliderSetting(
    super.label, {
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.minLabel,
    this.maxLabel,
  });

  /// The lowest value.
  final int min;

  /// The highest value.
  final int max;

  /// Reads the current value.
  final int Function() value;

  /// Sets the value the user picked.
  final void Function(int) onChanged;

  /// The text at the low end, if any.
  final String? minLabel;

  /// The text at the high end, if any.
  final String? maxLabel;
}

/// A check box.
class VisToggleSetting extends VisSetting {
  /// A check box that reads [value] and reports to [onChanged].
  const VisToggleSetting(
    super.label, {
    required this.value,
    required this.onChanged,
  });

  /// Reads whether it is checked.
  final bool Function() value;

  /// Sets whether it is checked.
  final void Function(bool) onChanged;
}

/// A drop-down list.
class VisChoiceSetting extends VisSetting {
  /// A list of [options] to pick one of.
  const VisChoiceSetting(
    super.label, {
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// The choices' names.
  final List<String> options;

  /// Reads the index in [options] of the current choice.
  final int Function() value;

  /// Picks the choice at an index in [options].
  final void Function(int) onChanged;
}

/// A color (`0xRRGGBB`): a swatch that opens a color picker, with a button
/// restoring the default.
class VisColorSetting extends VisSetting {
  /// A color that reads [value] and reports to [onChanged].
  const VisColorSetting(
    super.label, {
    required this.value,
    required this.onChanged,
    required this.onDefault,
  });

  /// Reads the current color.
  final int Function() value;

  /// Sets the color the user picked.
  final void Function(int) onChanged;

  /// Restores the default color.
  final void Function() onDefault;
}

/// One visualization of a [VisPlugin].
abstract class VisModule {
  /// The module's name, as the host shows it.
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

  /// The set's name, as the host shows it.
  String get description;

  /// The visualizations in the set.
  List<VisModule> get modules;

  /// The configuration to keep between runs, as JSON-encodable data.
  Object? saveConfig();

  /// Restores a configuration [saveConfig] returned.
  void loadConfig(Object? config);
}
