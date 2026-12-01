import "dart:math";

import "preset.dart";
import "preset_error.dart";
import "preset_expression.dart";

/// How each function is called.
const Map<String, String> presetSignatures = {
  "sin": "sin(a)",
  "cos": "cos(a)",
  "tan": "tan(a)",
  "asin": "asin(a)",
  "acos": "acos(a)",
  "atan": "atan(a)",
  "atan2": "atan2(y, x)",
  "sqrt": "sqrt(a)",
  "exp": "exp(a)",
  "log": "log(a)",
  "pow": "pow(a, b)",
  "abs": "abs(a)",
  "sign": "sign(a)",
  "floor": "floor(a)",
  "ceil": "ceil(a)",
  "round": "round(a)",
  "fract": "fract(a)",
  "min": "min(a, b)",
  "max": "max(a, b)",
  "clamp": "clamp(a, low, high)",
  "mix": "mix(a, b, t)",
  "step": "step(edge, a)",
  "smoothstep": "smoothstep(a, b, v)",
  "if": "if(condition, a, b)",
  "select": "select(k, first, second, ...)",
  "rand": "rand()",
  "rgb": "rgb(r, g, b), each from 0 to 1",
  "hsv": "hsv(h, s, v), each from 0 to 1",
  "spec": "spec(f), f from 0 (low) to 1 (high)",
  "specl": "specl(f)",
  "specr": "specr(f)",
  "wave": "wave(p), p from 0 (oldest) to 1 (newest)",
  "wavel": "wavel(p)",
  "waver": "waver(p)",
};

/// What to do about [error] in [source], or null where nothing can be said
/// that is sure to help. The engine's own message says what is wrong; this
/// adds how to put it right.
String? presetErrorHelp(PresetError error, String source) {
  final message = error.message;
  String? quoted() => RegExp('"([^"]*)"').firstMatch(message)?[1];
  bool says(String part) => message.contains(part);

  if (says("first line must be")) {
    return "Make the very first line amped-preset 1, with nothing above it, "
        "not even a comment or a blank line.";
  }
  if (says("needs a newer Amped")) {
    return "This studio reads format 1. If the preset uses nothing newer, "
        "change the first line to amped-preset 1.";
  }
  if (says('needs a "name:"')) {
    return "Add a line such as name: My preset under the first line.";
  }
  if (says("at least one [shape]")) {
    return "A shape is what draws. For example:\n"
        "[shape wave]\npoints: 256\nx = mix(-xmax, xmax, i)\ny = wave(i) * 0.5";
  }
  if (says('needs a "points:"')) {
    return "Add a line such as points: 256 right under the shape's header, "
        "above its code.";
  }
  if (says("properties come before its code")) {
    return "Move this line up, to just under the block's header.";
  }
  if (says("Expected a control or a block")) {
    return "Above the first block go only name:, author:, description:, "
        "title: and controls. Code belongs in a block, such as [frame].";
  }
  if (says("is read before it has a value")) {
    final name = quoted();
    return "If it should carry over from frame to frame, give it a starting "
        "value in [init], such as $name = 0. A variable first set in [warp], "
        "[palette] or a shape belongs to that block alone.";
  }
  if (says("Nothing is called")) {
    final name = quoted()!;
    final close = _closest(name, {
      ...PresetSlots.inputs,
      ...PresetSlots.shapeInputs,
      ..._declared(source),
    });
    return close != null
        ? 'Did you mean "$close"?'
        : "Check the spelling. A variable of your own must be set on an "
              "earlier line before it is read.";
  }
  if (says("There is no function called")) {
    final close = _closest(quoted()!, PresetExpressionCompiler.functions);
    return close != null
        ? "Did you mean ${presetSignatures[close]}?"
        : "The language reference lists every function. A preset can't "
              "define its own.";
  }
  if (message.startsWith('"') && says(" takes ") && says("argument")) {
    final signature = presetSignatures[quoted()];
    return signature == null ? null : "It is called as $signature.";
  }
  if (says("is read-only")) {
    return "Inputs, controls and repeat counters can't be changed. Put the "
        "result in a variable with a name of your own.";
  }
  if (says("is shared by the whole preset")) {
    final name = quoted();
    return "This block can read $name. To change it here, copy it into a "
        "variable of this block first, under another name.";
  }
  if (says("can't be used as a name")) {
    return "A name is lower case letters, digits and _, doesn't start with a "
        "digit, has at most 32 characters, and isn't already a keyword, "
        "function, input or output.";
  }
  if (says(" holds a ")) {
    return "A variable keeps the type it was first given. Use another name "
        "for the other type.";
  }
  if (says("needs numbers, not a color") || says("needs numbers.")) {
    return "Colors can't be added, compared or multiplied. Blend two with "
        "mix(a, b, t), or work on numbers and make the color last with "
        "rgb(r, g, b) or hsv(h, s, v).";
  }
  if (says("can't be chained")) {
    return "Write it as two comparisons, such as 0 < x and x < 1.";
  }
  if (says('Expected ")"')) {
    return "Check that every ( has a matching ), and that arguments are "
        "separated by commas.";
  }
  if (says("The line ends too soon")) {
    return "Something is missing here: a value, or a closing parenthesis.";
  }
  if (says("is not part of the language")) {
    return switch (quoted() ?? "") {
      ";" => "Put each statement on its own line, without a semicolon.",
      "{" || "}" =>
        "Blocks have no braces. One starts at its [header] and "
            "runs to the next.",
      "&" => 'Write "and".',
      "|" => 'Write "or".',
      "!" => 'Write "not", or != to compare.',
      "#" =>
        "A #RRGGBB color can only be a control's default. In code, use "
            "rgb(r, g, b) with parts from 0 to 1.",
      "." => "A number can't end in a point: write 1 or 1.0.",
      "?" || ":" => "Choose between two values with if(condition, a, b).",
      "'" => "Code has no text values. Only controls have quoted labels.",
      _ => null,
    };
  }
  if (says("Each line sets a value")) {
    return "Write name = expression. To change a value, += -= *= and /= work "
        "too. A comment starts with //.";
  }
  if (says('This "repeat" has no "end"')) {
    return 'Add a line holding only "end" after the lines to be repeated.';
  }
  if (says("over the limit")) {
    return "The message shows what each block costs. Lower the points: of the "
        "dearest shape, use a smaller warp grid, or work out once in [frame] "
        "what every point repeats.";
  }
  if (says("nested too deeply") || says("expression is too long")) {
    return "Split it into several lines, keeping parts in variables.";
  }
  if (says("can only be read in")) {
    return "To use the value in another block, work it out there, or keep "
        "what you need in a variable set in [frame].";
  }
  return null;
}

/// The names [source] gives to controls and variables.
Set<String> _declared(String source) => {
  for (final match in RegExp(
    r"^\s*(?:(?:slider|toggle|choice|color)\s+)([a-z_][a-z0-9_]*)",
    multiLine: true,
  ).allMatches(source))
    match[1]!,
  for (final match in RegExp(
    r"^\s*([a-z_][a-z0-9_]*)\s*=(?!=)",
    multiLine: true,
  ).allMatches(source))
    match[1]!,
};

/// The one of [names] nearest to [name], if just one is near enough to be a
/// likely slip.
String? _closest(String name, Set<String> names) {
  final lower = name.toLowerCase();
  if (lower != name && names.contains(lower)) return lower;
  var best = name.length > 4 ? 3 : 2;
  String? found;
  var ties = 0;
  for (final candidate in names) {
    if (candidate == name) continue;
    final distance = _distance(lower, candidate);
    if (distance < best) {
      best = distance;
      found = candidate;
      ties = 1;
    } else if (distance == best) {
      ties++;
    }
  }
  // Very short names are all near each other.
  return ties == 1 && name.length > 2 ? found : null;
}

/// The changes of one letter, or swaps of two neighbors, from [a] to [b].
int _distance(String a, String b) {
  var before = List<int>.filled(b.length + 1, 0);
  var above = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, i);
    for (var j = 1; j <= b.length; j++) {
      row[j] = min(
        min(row[j - 1] + 1, above[j] + 1),
        above[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      );
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        row[j] = min(row[j], before[j - 2] + 1);
      }
    }
    before = above;
    above = row;
  }
  return above[b.length];
}
