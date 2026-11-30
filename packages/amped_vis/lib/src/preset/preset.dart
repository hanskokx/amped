import "dart:convert";
import "dart:math";

import "preset_error.dart";
import "preset_expression.dart";

/// The kinds of option a preset puts in its settings dialog.
enum PresetControlKind { slider, toggle, choice, color }

/// An option of a preset. Its value is a whole number: a slider's position,
/// 0 or 1 for a toggle, a choice's index, or a color as `0xRRGGBB`.
class PresetControl {
  const PresetControl({
    required this.kind,
    required this.id,
    required this.label,
    required this.initial,
    this.min = 0,
    this.max = 0,
    this.options = const [],
  });

  final PresetControlKind kind;
  final String id;
  final String label;
  final int initial;

  /// The smallest and largest values.
  final int min;
  final int max;

  /// A choice's options.
  final List<String> options;

  bool accepts(int value) => value >= min && value <= max;
}

/// One line of a block: puts what [eval] gives in [slot].
class PresetStatement {
  const PresetStatement(this.slot, this.eval);

  final int slot;
  final PresetEval eval;
}

/// The compiled code of a block.
class PresetBlock {
  PresetBlock(this.statements, this.defaults, this.operations);

  final List<PresetStatement> statements;

  /// The block's outputs and the values they return to before each run.
  final List<(int, double)> defaults;

  /// The operations one run counts as.
  final int operations;

  void run(PresetMemory memory) {
    final values = memory.values;
    for (var i = 0; i < defaults.length; i++) {
      final (slot, value) = defaults[i];
      values[slot] = value;
    }
    for (var i = 0; i < statements.length; i++) {
      final statement = statements[i];
      values[statement.slot] = statement.eval();
    }
  }
}

/// The slots of the outputs a shape's block sets.
class PresetShape {
  PresetShape({
    required this.name,
    required this.points,
    required this.dots,
    required this.add,
    required this.block,
    this.trail = true,
    this.kept = const [],
  });

  final String name;
  final int points;
  final bool dots;
  final bool add;
  final PresetBlock block;

  /// Whether it is part of the picture the next frame starts from. A shape
  /// without a trail is drawn over the finished picture.
  final bool trail;

  /// Where the variables are that keep a value for each point.
  final List<int> kept;
}

/// The warp block and its grid, in cells.
class PresetWarp {
  PresetWarp(this.columns, this.rows, this.block);

  final int columns;
  final int rows;
  final PresetBlock block;
}

/// The slots of the names the runtime reads and writes.
abstract final class PresetSlots {
  static const List<String> inputs = [
    "time",
    "dt",
    "frame",
    "position",
    "length",
    "xmax",
    "ymax",
    "pixel",
    "bass",
    "mid",
    "treble",
    "bass_rel",
    "mid_rel",
    "treble_rel",
    "beat",
    "pi",
    "tau",
  ];
  static const List<String> shapeInputs = ["n", "count", "i"];
  static const List<String> warpInputs = ["x", "y", "rad", "ang"];
  static const List<String> frameOutputs = [
    "background",
    "fade",
    "dim",
    "title_x",
    "title_y",
    "title_align",
    "title_size",
    "title_color",
    "title_alpha",
  ];
  static const List<String> warpOutputs = ["sx", "sy"];
  static const List<String> shapeOutputs = [
    "x",
    "y",
    "color",
    "alpha",
    "size",
    "move",
    "visible",
  ];

  /// Every built-in name, in slot order. The warp's `x` and `y` and a
  /// shape's are different names that happen to be spelled alike.
  static const List<String> _all = [
    ...inputs,
    ...shapeInputs,
    "warp.x",
    "warp.y",
    "rad",
    "ang",
    ...frameOutputs,
    ...warpOutputs,
    ...shapeOutputs,
  ];

  static int of(String name) {
    final slot = _all.indexOf(name);
    assert(slot >= 0, name);
    return slot;
  }

  static int get count => _all.length;
}

/// A preset, compiled and ready to run. Its code works on [memory], so one
/// preset can only run once at a time.
class Preset {
  Preset._({
    required this.source,
    required this.name,
    required this.author,
    required this.description,
    required this.controls,
    required this.controlSlots,
    required this.memory,
    required this.init,
    required this.frame,
    required this.warp,
    required this.palette,
    required this.shapes,
    required this.showTitle,
    required this.operations,
  });

  /// Compiles [source], or throws a [PresetError].
  factory Preset.parse(String source, {Random? random}) =>
      _PresetParser(source, random).parse();

  static const int formatVersion = 1;

  /// The extension a preset is saved with unless another is asked for.
  static const String extension = "ampvis";

  /// The extensions of preset files, [extension] first. They differ in name
  /// alone: a file of any of them holds the same language.
  static const List<String> extensions = [extension, "avz", "aviz"];

  /// Which of [extensions] the name of the file at [path] ends in, in either
  /// case, or null when it is no preset's name.
  static String? extensionOf(String path) {
    final name = path.toLowerCase();
    for (final extension in extensions) {
      if (name.endsWith(".$extension")) return extension;
    }
    return null;
  }

  static const int maxBytes = 64 * 1024;
  static const int maxShapes = 8;
  static const int maxPoints = 4096;
  static const int maxTotalPoints = 16384;
  static const int maxControls = 16;
  static const int maxVariables = 256;
  static const int maxOperations = 1000000;
  static const int maxRepeats = 64;
  static const int maxKept = 8;

  /// The entries of a `[palette]`, and so the times it runs in a frame.
  static const int paletteSize = 256;

  final String source;
  final String name;
  final String? author;
  final String? description;
  final List<PresetControl> controls;

  /// Where each control's value is kept, in the order of [controls].
  final List<int> controlSlots;

  final PresetMemory memory;
  final PresetBlock? init;
  final PresetBlock? frame;
  final PresetWarp? warp;

  /// Maps the picture's brightness to colors, when the preset has one.
  final PresetBlock? palette;
  final List<PresetShape> shapes;

  /// Whether the track's title is drawn over the picture until the user
  /// says otherwise.
  final bool showTitle;

  /// How far above the bottom edge the title's middle is, in coordinate
  /// units, unless `[frame]` sets `title_y`.
  static const double titleLift = 0.16;

  /// The size of the title's text in coordinate units, unless `[frame]` sets
  /// `title_size`, and the least and most it can be.
  static const double titleSize = 0.07;
  static const double minTitleSize = 0.03;
  static const double maxTitleSize = 0.4;

  /// The operations a frame counts as.
  final int operations;
}

/// A line of a block, or several joined by an open parenthesis.
typedef _Line = List<PresetToken>;

class _Property {
  _Property(this.key, this.value, this.line);

  final String key;
  final String value;
  final int line;
}

class _Source {
  _Source(this.kind, this.name, this.line);

  /// `init`, `frame`, `warp`, `palette` or `shape`.
  final String kind;

  /// A shape's name.
  final String name;

  /// The header's line.
  final int line;

  final List<_Property> properties = [];
  final List<_Line> lines = [];
}

class _PresetParser {
  _PresetParser(this.source, this.random);

  final String source;
  final Random? random;

  static const Set<String> _keywords = {
    "and",
    "or",
    "not",
    "on",
    "off",
    "slider",
    "toggle",
    "choice",
    "color",
    "repeat",
    "as",
    "end",
  };

  static final RegExp _identifier = RegExp(r"^[a-z_][a-z0-9_]{0,31}$");
  static final RegExp _version = RegExp(r"^amped-preset\s+(\d+)$");
  static final RegExp _information = RegExp(r"^([a-z_]+)\s*:(.*)$");
  static final RegExp _control = RegExp(r"^(slider|toggle|choice|color)\b");
  static final RegExp _header = RegExp(r"^\[\s*([a-z]+)(?:\s+(\S+))?\s*\]$");
  static final RegExp _property = RegExp(r"^([a-z_]+)\s*:\s*(.*)$");

  final Map<String, String> _info = {};
  final List<PresetControl> _controls = [];
  final List<_Source> _blocks = [];

  Never _fail(int line, String message, [int column = 1]) =>
      throw PresetError(line, column, message);

  /// [line] without its `//` comment, which a quoted string can't start.
  static String _uncommented(String line) {
    var quoted = false;
    for (var i = 0; i < line.length; i++) {
      if (line[i] == '"') quoted = !quoted;
      if (!quoted && line.startsWith("//", i)) return line.substring(0, i);
    }
    return line;
  }

  Preset parse() {
    if (utf8.encode(source).length > Preset.maxBytes) {
      _fail(1, "A preset can be at most 64 KiB.");
    }
    _read();
    return _compile();
  }

  void _read() {
    var text = source;
    if (text.startsWith("﻿")) text = text.substring(1);
    final lines = text.split("\n");
    final version = _version.firstMatch(_uncommented(lines.first).trim());
    if (version == null) {
      _fail(1, 'The first line must be "amped-preset 1".');
    }
    final number = int.tryParse(version[1]!);
    if (number == null || number > Preset.formatVersion) {
      _fail(1, "This preset needs a newer Amped.");
    }
    if (number < 1) _fail(1, 'The first line must be "amped-preset 1".');

    _Source? block;
    for (var index = 1; index < lines.length; index++) {
      final number = index + 1;
      final raw = lines[index].trimRight();
      final trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed.startsWith("//")) continue;

      // Information is read whole, so that it can hold a web address.
      if (block == null) {
        final info = _information.firstMatch(trimmed);
        if (info != null) {
          _readInformation(number, info[1]!, info[2]!.trim());
          continue;
        }
      }

      final line = _uncommented(raw).trim();
      if (line.startsWith("[")) {
        block = _readHeader(number, line);
        continue;
      }
      if (block == null) {
        if (!_control.hasMatch(line)) {
          _fail(number, "Expected a control or a block.");
        }
        _readControl(number, line);
        continue;
      }
      final property = _property.firstMatch(line);
      if (property != null) {
        if (block.lines.isNotEmpty) {
          _fail(number, "A block's properties come before its code.");
        }
        block.properties.add(_Property(property[1]!, property[2]!, number));
        continue;
      }

      // Join lines while a parenthesis is open.
      final tokens = <PresetToken>[];
      var open = 0;
      var at = index;
      while (true) {
        final code = _uncommented(lines[at].trimRight());
        final more = tokenizePresetLine(code, at + 1);
        for (final token in more) {
          if (token.text == "(") open++;
          if (token.text == ")") open--;
        }
        tokens.addAll(more);
        if (open <= 0 || at + 1 >= lines.length) break;
        if (lines[at + 1].trimLeft().startsWith("[")) break;
        at++;
      }
      index = at;
      block.lines.add(tokens);
    }
    if ((_info["name"] ?? "").isEmpty) _fail(1, 'A preset needs a "name:".');
    if (!_blocks.any((b) => b.kind == "shape")) {
      _fail(lines.length, "A preset needs at least one [shape] block.");
    }
  }

  void _readInformation(int line, String key, String value) {
    if (!const {"name", "author", "description", "title"}.contains(key)) {
      _fail(line, 'There is no "$key:" line.');
    }
    if (key == "title" && value != "on" && value != "off") {
      _fail(line, '"title:" is "on" or "off".');
    }
    if (_controls.isNotEmpty) {
      _fail(line, '"$key:" comes before the controls.');
    }
    if (_info.containsKey(key)) _fail(line, '"$key:" is given twice.');
    if (key == "name" && (value.isEmpty || value.length > 80)) {
      _fail(line, "The name must be 1 to 80 characters.");
    }
    _info[key] = value;
  }

  _Source _readHeader(int line, String text) {
    final match = _header.firstMatch(text);
    final kind = match?[1];
    final name = match?[2];
    if (match == null ||
        !const {"init", "frame", "warp", "palette", "shape"}.contains(kind)) {
      _fail(
        line,
        "Expected [init], [frame], [warp], [palette] or [shape NAME].",
      );
    }
    if (kind == "shape") {
      if (name == null || !_identifier.hasMatch(name)) {
        _fail(line, "A shape needs a name in lower case, like [shape ring].");
      }
      if (_blocks.any((b) => b.kind == "shape" && b.name == name)) {
        _fail(line, 'There is already a shape called "$name".');
      }
      if (_blocks.where((b) => b.kind == "shape").length == Preset.maxShapes) {
        _fail(line, "A preset can have at most ${Preset.maxShapes} shapes.");
      }
    } else {
      if (name != null) _fail(line, "[$kind] takes no name.");
      if (_blocks.any((b) => b.kind == kind)) {
        _fail(line, "There is already a [$kind] block.");
      }
    }
    final block = _Source(kind!, name ?? "", line);
    _blocks.add(block);
    return block;
  }

  static const String _id = r"(\S+)\s+";
  static const String _label = r'"([^"]*)"\s*';
  static final RegExp _slider = RegExp(
    "^slider\\s+$_id$_label"
    r"(-?\d+)\s*\.\.\s*(-?\d+)\s*=\s*(-?\d+)$",
  );
  static final RegExp _toggle = RegExp(
    "^toggle\\s+$_id$_label"
    r"=\s*(on|off)$",
  );
  static final RegExp _choice = RegExp(
    "^choice\\s+$_id$_label"
    r'("[^"]*"(?:\s*\|\s*"[^"]*")*)\s*=\s*"([^"]*)"$',
  );
  static final RegExp _color = RegExp(
    "^color\\s+$_id$_label"
    r"=\s*#([0-9A-Fa-f]{6})$",
  );

  void _readControl(int line, String text) {
    final PresetControl control;
    if (_slider.firstMatch(text) case final m?) {
      int limit(String digits) {
        final value = int.tryParse(digits);
        if (value == null || value.abs() > 1000000) {
          _fail(line, "Slider numbers go from -1000000 to 1000000.");
        }
        return value;
      }

      final min = limit(m[3]!), max = limit(m[4]!), initial = limit(m[5]!);
      if (min >= max) _fail(line, "A slider's range must go upwards.");
      if (initial < min || initial > max) {
        _fail(line, "The default is outside the slider's range.");
      }
      control = PresetControl(
        kind: PresetControlKind.slider,
        id: m[1]!,
        label: m[2]!,
        min: min,
        max: max,
        initial: initial,
      );
    } else if (_toggle.firstMatch(text) case final m?) {
      control = PresetControl(
        kind: PresetControlKind.toggle,
        id: m[1]!,
        label: m[2]!,
        max: 1,
        initial: m[3] == "on" ? 1 : 0,
      );
    } else if (_choice.firstMatch(text) case final m?) {
      final options = [
        for (final option in RegExp('"([^"]*)"').allMatches(m[3]!)) option[1]!,
      ];
      if (options.length < 2 || options.length > 16) {
        _fail(line, "A choice has 2 to 16 options.");
      }
      final initial = options.indexOf(m[4]!);
      if (initial < 0) _fail(line, "The default isn't one of the options.");
      control = PresetControl(
        kind: PresetControlKind.choice,
        id: m[1]!,
        label: m[2]!,
        options: options,
        max: options.length - 1,
        initial: initial,
      );
    } else if (_color.firstMatch(text) case final m?) {
      control = PresetControl(
        kind: PresetControlKind.color,
        id: m[1]!,
        label: m[2]!,
        max: 0xffffff,
        initial: int.parse(m[3]!, radix: 16),
      );
    } else {
      final kind = _control.firstMatch(text)![1]!;
      final form = switch (kind) {
        "slider" => 'slider id "Label" 0..10 = 5',
        "toggle" => 'toggle id "Label" = on',
        "choice" => 'choice id "Label" "A" | "B" = "A"',
        _ => 'color id "Label" = #ff8800',
      };
      _fail(line, "Write a $kind like this: $form");
    }
    if (!_identifier.hasMatch(control.id) || _isReserved(control.id)) {
      _fail(line, '"${control.id}" can\'t be used as a name.');
    }
    if (_controls.any((c) => c.id == control.id)) {
      _fail(line, 'There is already a control called "${control.id}".');
    }
    if (_controls.length == Preset.maxControls) {
      _fail(line, "A preset can have at most ${Preset.maxControls} controls.");
    }
    _controls.add(control);
  }

  static bool _isReserved(String name) =>
      _keywords.contains(name) ||
      PresetExpressionCompiler.functions.contains(name) ||
      PresetSlots.inputs.contains(name) ||
      PresetSlots.shapeInputs.contains(name) ||
      PresetSlots.warpInputs.contains(name) ||
      PresetSlots.frameOutputs.contains(name) ||
      PresetSlots.warpOutputs.contains(name) ||
      PresetSlots.shapeOutputs.contains(name);

  late final PresetMemory _memory = PresetMemory(
    PresetSlots.count + Preset.maxControls + Preset.maxVariables,
    random: random,
  );

  /// The names every block can read.
  final Map<String, PresetSymbol> _globals = {};

  /// The variables first assigned in `[init]` or `[frame]`.
  final Set<String> _shared = {};

  int _nextSlot = PresetSlots.count;
  int _variables = 0;

  Preset _compile() {
    for (final name in PresetSlots.inputs) {
      _globals[name] = PresetSymbol(
        PresetSlots.of(name),
        PresetType.number,
        writable: false,
      );
    }
    final controlSlots = <int>[];
    for (final control in _controls) {
      controlSlots.add(_nextSlot);
      _globals[control.id] = PresetSymbol(
        _nextSlot++,
        control.kind == PresetControlKind.color
            ? PresetType.color
            : PresetType.number,
        writable: false,
      );
    }

    _Source? find(String kind) =>
        _blocks.where((b) => b.kind == kind).firstOrNull;

    final initSource = find("init");
    final init = initSource == null ? null : _compileBlock(initSource);
    final frameSource = find("frame");
    final frame = frameSource == null ? null : _compileBlock(frameSource);

    PresetWarp? warp;
    final warpSource = find("warp");
    if (warpSource != null) {
      var columns = 32, rows = 24;
      for (final property in _properties(warpSource, const {"grid"})) {
        final m = RegExp(r"^(\d+)x(\d+)$").firstMatch(property.value);
        columns = int.tryParse(m?[1] ?? "") ?? 0;
        rows = int.tryParse(m?[2] ?? "") ?? 0;
        if (columns < 2 || columns > 64 || rows < 2 || rows > 48) {
          _fail(property.line, "A grid goes from 2x2 to 64x48.");
        }
      }
      warp = PresetWarp(columns, rows, _compileBlock(warpSource));
    }

    final paletteSource = find("palette");
    final palette = paletteSource == null ? null : _compileBlock(paletteSource);

    final shapes = <PresetShape>[];
    var totalPoints = 0;
    for (final source in _blocks.where((b) => b.kind == "shape")) {
      int? points;
      var dots = false, add = false, trail = true;
      var keep = <String>[];
      var keepLine = source.line;
      for (final property in _properties(source, const {
        "points",
        "draw",
        "blend",
        "trail",
        "keep",
      })) {
        final value = property.value;
        switch (property.key) {
          case "points":
            points = int.tryParse(value);
            if (points == null || points < 1 || points > Preset.maxPoints) {
              _fail(
                property.line,
                '"points" is a whole number from 1 to ${Preset.maxPoints}.',
              );
            }
          case "draw":
            if (value != "lines" && value != "dots") {
              _fail(property.line, '"draw" is "lines" or "dots".');
            }
            dots = value == "dots";
          case "trail":
            if (value != "on" && value != "off") {
              _fail(property.line, '"trail" is "on" or "off".');
            }
            trail = value == "on";
          case "keep":
            keep = [for (final part in value.split(",")) part.trim()];
            keepLine = property.line;
            if (keep.length > Preset.maxKept) {
              _fail(
                property.line,
                "A shape can keep at most ${Preset.maxKept} variables.",
              );
            }
          default:
            if (value != "normal" && value != "add") {
              _fail(property.line, '"blend" is "normal" or "add".');
            }
            add = value == "add";
        }
      }
      if (points == null) {
        _fail(source.line, 'A shape needs a "points:" line.');
      }
      totalPoints += points;
      if (totalPoints > Preset.maxTotalPoints) {
        _fail(
          source.line,
          "All shapes together can have at most "
          "${Preset.maxTotalPoints} points.",
        );
      }
      final kept = <String, int>{};
      for (final name in keep) {
        if (!_identifier.hasMatch(name) ||
            _isReserved(name) ||
            _globals.containsKey(name) ||
            kept.containsKey(name)) {
          _fail(keepLine, '"$name" can\'t be used as a name here.');
        }
        _countVariable(keepLine, 1);
        kept[name] = _nextSlot++;
      }
      shapes.add(
        PresetShape(
          name: source.name,
          points: points,
          dots: dots,
          add: add,
          trail: trail,
          kept: List.unmodifiable(kept.values),
          block: _compileBlock(source, kept),
        ),
      );
    }

    final costs = <String, int>{
      if (frame != null) "[frame]": frame.operations,
      if (warp != null)
        "[warp]": warp.block.operations * (warp.columns + 1) * (warp.rows + 1),
      if (palette != null) "[palette]": palette.operations * Preset.paletteSize,
      for (final shape in shapes)
        // A kept variable is read and written for each point.
        "[shape ${shape.name}]":
            (shape.block.operations + 2 * shape.kept.length) * shape.points,
    };
    final total = costs.values.fold(0, (a, b) => a + b);
    if (total > Preset.maxOperations) {
      final parts = [
        for (final MapEntry(:key, :value) in costs.entries) "$key $value",
      ].join(", ");
      _fail(
        1,
        "A frame would take $total operations, over the limit of "
        "${Preset.maxOperations} ($parts).",
      );
    }

    return Preset._(
      source: this.source,
      name: _info["name"]!,
      author: _info["author"],
      description: _info["description"],
      controls: List.unmodifiable(_controls),
      controlSlots: controlSlots,
      memory: _memory,
      init: init,
      frame: frame,
      warp: warp,
      palette: palette,
      shapes: shapes,
      showTitle: _info["title"] == "on",
      operations: total,
    );
  }

  Iterable<_Property> _properties(_Source source, Set<String> known) {
    final seen = <String>{};
    for (final property in source.properties) {
      if (!known.contains(property.key)) {
        _fail(
          property.line,
          'This block has no "${property.key}:" property.',
        );
      }
      if (!seen.add(property.key)) {
        _fail(property.line, '"${property.key}:" is given twice.');
      }
    }
    return source.properties;
  }

  void _countVariable(int line, int column) {
    if (++_variables > Preset.maxVariables) {
      _fail(
        line,
        "A preset can have at most ${Preset.maxVariables} variables.",
        column,
      );
    }
  }

  /// Compiles [source]'s lines. [kept] are the names of a shape's variables
  /// that keep a value for each point, with their slots.
  PresetBlock _compileBlock(
    _Source source, [
    Map<String, int> kept = const {},
  ]) {
    if (source.kind == "init" || source.kind == "frame") {
      if (source.properties.isNotEmpty) _properties(source, const {});
    }
    final shared = source.kind == "init" || source.kind == "frame";

    // This block's own names: its inputs, outputs and local variables.
    final own = <String, PresetSymbol>{};
    final defaults = <(int, double)>[];

    void input(String name, [String? slot]) {
      own[name] = PresetSymbol(
        PresetSlots.of(slot ?? name),
        PresetType.number,
        writable: false,
      );
    }

    void output(String name, double value, [PresetType? type]) {
      final slot = PresetSlots.of(name);
      own[name] = PresetSymbol(slot, type ?? PresetType.number);
      defaults.add((slot, value));
    }

    switch (source.kind) {
      case "frame":
        output("background", 0, PresetType.color);
        output("fade", 0);
        output("dim", 0);
        // Their defaults depend on the picture, so the runtime sets them.
        for (final name in PresetSlots.frameOutputs) {
          own[name] ??= PresetSymbol(
            PresetSlots.of(name),
            name == "title_color" ? PresetType.color : PresetType.number,
          );
        }
      case "palette":
        input("i");
        output("color", 0, PresetType.color);
      case "warp":
        input("x", "warp.x");
        input("y", "warp.y");
        input("rad");
        input("ang");
        // Their defaults are the grid point, which the runtime sets.
        own["sx"] = PresetSymbol(PresetSlots.of("sx"), PresetType.number);
        own["sy"] = PresetSymbol(PresetSlots.of("sy"), PresetType.number);
      case "shape":
        PresetSlots.shapeInputs.forEach(input);
        output("x", 0);
        output("y", 0);
        output("color", 0xffffff, PresetType.color);
        output("alpha", 1);
        output("size", 0);
        output("move", 0);
        output("visible", 1);
    }
    for (final MapEntry(:key, :value) in kept.entries) {
      own[key] = PresetSymbol(value, PresetType.number);
    }

    PresetSymbol? find(String name) => own[name] ?? _globals[name];

    PresetSymbol read(PresetToken token) {
      final symbol = find(token.text);
      if (symbol != null) return symbol;
      final name = token.text;
      final String message;
      if (_assignedAnywhere(name)) {
        message =
            '"$name" is read before it has a value. '
            "Set it in [init], or earlier in this block.";
      } else if (PresetSlots.shapeInputs.contains(name)) {
        message = name == "i"
            ? '"i" can only be read in a [shape] or [palette].'
            : '"$name" can only be read in a [shape].';
      } else if (name == "rad" || name == "ang") {
        message = '"$name" can only be read in [warp].';
      } else if (name == "x" || name == "y") {
        message = '"$name" can only be read in [warp] or a [shape].';
      } else if (_isReserved(name)) {
        message = '"$name" can\'t be read here.';
      } else {
        message = 'Nothing is called "$name".';
      }
      _fail(token.line, message, token.column);
    }

    final statements = <PresetStatement>[];
    var operations = 0;
    // An open `repeat`: where its lines start in `statements`, how often
    // they run, its counter's name and slot, and its operations so far.
    ({PresetToken at, int start, int times, String name, int slot, int before})?
    loop;
    for (final tokens in source.lines) {
      final target = tokens.first;
      final name = target.text;
      if (name == "repeat") {
        if (loop != null) {
          _fail(target.line, 'A "repeat" can\'t hold another.', target.column);
        }
        final times = tokens.length == 4 ? int.tryParse(tokens[1].text) : null;
        if (times == null || tokens[2].text != "as") {
          _fail(
            target.line,
            "Write it like this: repeat 4 as k",
            target.column,
          );
        }
        if (times < 1 || times > Preset.maxRepeats) {
          _fail(
            target.line,
            "A repeat runs 1 to ${Preset.maxRepeats} times.",
            tokens[1].column,
          );
        }
        final counter = tokens[3];
        if (!_identifier.hasMatch(counter.text) ||
            _isReserved(counter.text) ||
            find(counter.text) != null) {
          _fail(
            counter.line,
            '"${counter.text}" can\'t be used as a name here.',
            counter.column,
          );
        }
        _countVariable(counter.line, counter.column);
        final slot = _nextSlot++;
        own[counter.text] = PresetSymbol(
          slot,
          PresetType.number,
          writable: false,
        );
        loop = (
          at: target,
          start: statements.length,
          times: times,
          name: counter.text,
          slot: slot,
          before: operations,
        );
        continue;
      }
      if (name == "end") {
        if (loop == null || tokens.length != 1) {
          _fail(target.line, 'Unexpected "end".', target.column);
        }
        // Written out once per round, so running a block stays a plain walk
        // down its statements.
        final (:times, :slot, :start, :before, name: counter, at: _) = loop;
        final cost = (operations - before) * times;
        if (before + cost > Preset.maxOperations) {
          _fail(
            target.line,
            "This repeat takes more than ${Preset.maxOperations} operations.",
            target.column,
          );
        }
        operations = before + cost;
        final body = statements.sublist(start);
        statements.length = start;
        for (var round = 0; round < times; round++) {
          final value = round.toDouble();
          statements
            ..add(PresetStatement(slot, () => value))
            ..addAll(body);
        }
        own.remove(counter);
        loop = null;
        continue;
      }
      const assignments = {"=", "+=", "-=", "*=", "/="};
      if (target.kind != PresetTokenKind.name ||
          tokens.length < 2 ||
          !assignments.contains(tokens[1].text)) {
        _fail(
          target.line,
          "Each line sets a value: name = expression.",
          target.column,
        );
      }
      final operator = tokens[1].text;
      if (tokens.length < 3) {
        _fail(tokens[1].line, "The line ends too soon.", tokens[1].column);
      }

      final compiler = PresetExpressionCompiler(tokens, _memory, read)
        ..position = 2;
      final (type, eval) = compiler.compile();

      var symbol = find(name);
      if (symbol != null) {
        if (!symbol.writable) {
          _fail(target.line, '"$name" is read-only.', target.column);
        }
        if (!shared && _shared.contains(name)) {
          _fail(
            target.line,
            '"$name" is shared by the whole preset, so only [init] and '
            "[frame] can change it.",
            target.column,
          );
        }
        if (symbol.type != type) {
          _fail(
            target.line,
            '"$name" holds a ${symbol.type.label}, not a ${type.label}.',
            target.column,
          );
        }
      } else {
        if (operator != "=") {
          _fail(
            target.line,
            '"$name" is read before it has a value. '
            "Set it in [init], or earlier in this block.",
            target.column,
          );
        }
        if (!_identifier.hasMatch(name) || _isReserved(name)) {
          _fail(
            target.line,
            '"$name" can\'t be used as a name.',
            target.column,
          );
        }
        _countVariable(target.line, target.column);
        symbol = PresetSymbol(_nextSlot++, type);
        if (shared) {
          _globals[name] = symbol;
          _shared.add(name);
        } else {
          own[name] = symbol;
        }
      }

      var value = eval;
      if (operator != "=") {
        if (type != PresetType.number) {
          _fail(target.line, '"$operator" needs numbers.', tokens[1].column);
        }
        final values = _memory.values;
        final slot = symbol.slot;
        value = switch (operator) {
          "+=" => () => presetSafe(values[slot] + eval()),
          "-=" => () => presetSafe(values[slot] - eval()),
          "*=" => () => presetSafe(values[slot] * eval()),
          _ => () => presetSafe(values[slot] / eval()),
        };
      }
      operations += compiler.operations + (operator == "=" ? 1 : 3);
      statements.add(PresetStatement(symbol.slot, value));
    }
    if (loop != null) {
      _fail(loop.at.line, 'This "repeat" has no "end".', loop.at.column);
    }
    return PresetBlock(statements, defaults, operations);
  }

  bool _assignedAnywhere(String name) => _blocks.any(
    (block) => block.lines.any(
      (line) =>
          line.length > 1 && line.first.text == name && line[1].text == "=",
    ),
  );
}
