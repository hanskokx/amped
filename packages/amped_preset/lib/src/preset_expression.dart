import "dart:math";
import "dart:typed_data";

import "preset_audio.dart";
import "preset_error.dart";

/// The two types of the preset language. A color is held in a `double` as
/// `0xRRGGBB`, so that every value is evaluated the same way.
enum PresetType {
  number,
  color;

  String get label => name;
}

/// A compiled expression.
typedef PresetEval = double Function();

/// Where a name's value is kept.
class PresetSymbol {
  const PresetSymbol(this.slot, this.type, {this.writable = true});

  final int slot;
  final PresetType type;
  final bool writable;
}

/// What compiled code runs against.
class PresetMemory {
  PresetMemory(int slots, {Random? random})
    : values = Float64List(slots),
      random = random ?? Random();

  final Float64List values;
  final PresetAudio audio = PresetAudio();
  final Random random;
}

/// [value], or 0 when it is infinite or not a number: the language's safe
/// arithmetic.
@pragma("vm:prefer-inline")
double presetSafe(double value) => value - value == 0 ? value : 0;

class PresetToken {
  const PresetToken(this.kind, this.text, this.line, this.column);

  final PresetTokenKind kind;
  final String text;
  final int line;
  final int column;
}

enum PresetTokenKind { name, number, symbol, end }

final RegExp _tokenPattern = RegExp(
  r"(\s+)|(\d+(?:\.\d+)?|\.\d+)|([A-Za-z_][A-Za-z0-9_]*)|"
  r"(\+=|-=|\*=|/=|<=|>=|==|!=|[-+*/%^()<>=,])",
);

/// The tokens of [text], which starts at [column] (from 1) of [line].
List<PresetToken> tokenizePresetLine(String text, int line, [int column = 1]) {
  final tokens = <PresetToken>[];
  var at = 0;
  while (at < text.length) {
    final match = _tokenPattern.matchAsPrefix(text, at);
    if (match == null) {
      throw PresetError(
        line,
        column + at,
        '"${String.fromCharCode(text.substring(at).runes.first)}" '
        "is not part of the language.",
      );
    }
    final kind = match[2] != null
        ? PresetTokenKind.number
        : match[3] != null
        ? PresetTokenKind.name
        : match[4] != null
        ? PresetTokenKind.symbol
        : null;
    if (kind != null) {
      tokens.add(PresetToken(kind, match[0]!, line, column + at));
    }
    at = match.end;
  }
  return tokens;
}

class _Node {
  const _Node(this.type, this.eval, this.height);

  final PresetType type;
  final PresetEval eval;

  /// The depth of the tree, which is the depth of the calls that evaluate it.
  final int height;
}

/// Compiles one expression from [tokens] into a closure, checking types and
/// counting operations.
class PresetExpressionCompiler {
  PresetExpressionCompiler(this.tokens, this.memory, this.lookup);

  final List<PresetToken> tokens;
  final PresetMemory memory;

  /// The symbol a name refers to, or throws a [PresetError] saying why it
  /// can't be read.
  final PresetSymbol Function(PresetToken name) lookup;

  static const int maxNesting = 64;
  static const int maxHeight = 256;

  int position = 0;

  /// The operations compiled so far.
  int operations = 0;

  int _nesting = 0;

  PresetToken get _peek => position < tokens.length
      ? tokens[position]
      : PresetToken(
          PresetTokenKind.end,
          "",
          tokens.last.line,
          tokens.last.column + tokens.last.text.length,
        );

  PresetToken _take() {
    final token = _peek;
    position++;
    return token;
  }

  bool _takeIf(String text) {
    if (_peek.text != text) return false;
    position++;
    return true;
  }

  Never _fail(PresetToken at, String message) =>
      throw PresetError(at.line, at.column, message);

  void _expect(String text) {
    if (!_takeIf(text)) _fail(_peek, 'Expected "$text".');
  }

  /// Compiles the rest of the tokens as one expression.
  (PresetType, PresetEval) compile() {
    final node = _or();
    if (_peek.kind != PresetTokenKind.end) {
      _fail(_peek, 'Unexpected "${_peek.text}".');
    }
    return (node.type, node.eval);
  }

  _Node _node(PresetToken at, PresetType type, int below, PresetEval eval) {
    if (below >= maxHeight) {
      _fail(at, "This expression is too long. Split it into several lines.");
    }
    return _Node(type, eval, below + 1);
  }

  T _nested<T>(PresetToken at, T Function() parse) {
    if (++_nesting > maxNesting) {
      _fail(at, "This expression is nested too deeply.");
    }
    final result = parse();
    _nesting--;
    return result;
  }

  void _number(_Node node, PresetToken at) {
    if (node.type != PresetType.number) {
      _fail(at, '"${at.text}" needs numbers, not a color.');
    }
  }

  _Node _binary(PresetToken at, _Node a, _Node b, PresetEval eval) {
    _number(a, at);
    _number(b, at);
    operations++;
    return _node(at, PresetType.number, max(a.height, b.height), eval);
  }

  _Node _or() {
    var left = _and();
    while (_peek.text == "or") {
      final at = _take();
      final a = left.eval, right = _and();
      final b = right.eval;
      left = _binary(at, left, right, () => a() != 0 || b() != 0 ? 1 : 0);
    }
    return left;
  }

  _Node _and() {
    var left = _not();
    while (_peek.text == "and") {
      final at = _take();
      final a = left.eval, right = _not();
      final b = right.eval;
      left = _binary(at, left, right, () => a() != 0 && b() != 0 ? 1 : 0);
    }
    return left;
  }

  _Node _not() {
    if (_peek.text != "not") return _comparison();
    final at = _take();
    final value = _nested(at, _not);
    _number(value, at);
    operations++;
    final a = value.eval;
    return _node(at, PresetType.number, value.height, () => a() == 0 ? 1 : 0);
  }

  static const Set<String> _comparisons = {"<", "<=", ">", ">=", "==", "!="};

  _Node _comparison() {
    final left = _sum();
    if (!_comparisons.contains(_peek.text)) return left;
    final at = _take();
    final right = _sum();
    final a = left.eval, b = right.eval;
    final PresetEval eval = switch (at.text) {
      "<" => () => a() < b() ? 1 : 0,
      "<=" => () => a() <= b() ? 1 : 0,
      ">" => () => a() > b() ? 1 : 0,
      ">=" => () => a() >= b() ? 1 : 0,
      "==" => () => a() == b() ? 1 : 0,
      _ => () => a() != b() ? 1 : 0,
    };
    final result = _binary(at, left, right, eval);
    if (_comparisons.contains(_peek.text)) {
      _fail(_peek, 'Comparisons can\'t be chained. Join them with "and".');
    }
    return result;
  }

  _Node _sum() {
    var left = _product();
    while (_peek.text == "+" || _peek.text == "-") {
      final at = _take();
      final right = _product();
      final a = left.eval, b = right.eval;
      left = _binary(
        at,
        left,
        right,
        at.text == "+"
            ? () => presetSafe(a() + b())
            : () => presetSafe(a() - b()),
      );
    }
    return left;
  }

  _Node _product() {
    var left = _negation();
    while (_peek.text == "*" || _peek.text == "/" || _peek.text == "%") {
      final at = _take();
      final right = _negation();
      final a = left.eval, b = right.eval;
      final PresetEval eval = switch (at.text) {
        "*" => () => presetSafe(a() * b()),
        "/" => () => presetSafe(a() / b()),
        _ => () => presetModulo(a(), b()),
      };
      left = _binary(at, left, right, eval);
    }
    return left;
  }

  _Node _negation() {
    if (_peek.text != "-") return _power();
    final at = _take();
    final value = _nested(at, _negation);
    _number(value, at);
    operations++;
    final a = value.eval;
    return _node(at, PresetType.number, value.height, () => -a());
  }

  _Node _power() {
    final base = _primary();
    if (_peek.text != "^") return base;
    final at = _take();
    // Right to left, and the exponent may be negated.
    final exponent = _nested(at, _negation);
    final a = base.eval, b = exponent.eval;
    return _binary(
      at,
      base,
      exponent,
      () => presetSafe(pow(a(), b()).toDouble()),
    );
  }

  _Node _primary() {
    final token = _take();
    switch (token.kind) {
      case PresetTokenKind.number:
        final value = double.parse(token.text);
        if (!value.isFinite) _fail(token, "This number is too large.");
        return _Node(PresetType.number, () => value, 1);
      case PresetTokenKind.name:
        if (_peek.text == "(") return _call(token);
        if (const {"and", "or", "not"}.contains(token.text)) {
          _fail(token, '"${token.text}" needs parentheses around it here.');
        }
        final symbol = lookup(token);
        operations++;
        final values = memory.values;
        final slot = symbol.slot;
        return _Node(symbol.type, () => values[slot], 1);
      case PresetTokenKind.symbol:
        if (token.text == "(") {
          final inner = _nested(token, _or);
          _expect(")");
          return inner;
        }
        _fail(token, 'Unexpected "${token.text}".');
      case PresetTokenKind.end:
        _fail(token, "The line ends too soon.");
    }
  }

  _Node _call(PresetToken name) {
    _expect("(");
    final arguments = <_Node>[];
    final places = <PresetToken>[];
    // The operations of each argument, for the functions that compute only
    // one of them.
    final costs = <int>[];
    if (_peek.text != ")") {
      do {
        places.add(_peek);
        final before = operations;
        arguments.add(_nested(name, _or));
        costs.add(operations - before);
      } while (_takeIf(","));
    }
    _expect(")");
    operations++;
    final height = arguments.fold(0, (h, a) => max(h, a.height));

    void count(int wanted) {
      if (arguments.length != wanted) {
        _fail(
          name,
          '"${name.text}" takes $wanted '
          '${wanted == 1 ? "argument" : "arguments"}.',
        );
      }
    }

    List<PresetEval> numbers(int wanted) {
      count(wanted);
      for (var i = 0; i < wanted; i++) {
        if (arguments[i].type != PresetType.number) {
          _fail(places[i], '"${name.text}" needs a number here.');
        }
      }
      return [for (final argument in arguments) argument.eval];
    }

    _Node number(PresetEval eval) =>
        _node(name, PresetType.number, height, eval);
    _Node color(PresetEval eval) => _node(name, PresetType.color, height, eval);

    /// Counts only the dearest of the arguments from [first] on.
    void countDearest(int first) {
      final choices = costs.sublist(first);
      operations -= choices.fold(0, (a, b) => a + b) - choices.reduce(max);
    }

    if (name.text == "select") {
      if (arguments.length < 3) {
        _fail(name, '"select" takes an index and at least 2 choices.');
      }
      if (arguments[0].type != PresetType.number) {
        _fail(places[0], "The index must be a number.");
      }
      final type = arguments[1].type;
      for (var i = 2; i < arguments.length; i++) {
        if (arguments[i].type != type) {
          _fail(places[i], "The choices must be all numbers, or all colors.");
        }
      }
      countDearest(1);
      final index = arguments[0].eval;
      final choices = [for (final a in arguments.skip(1)) a.eval];
      final last = choices.length - 1;
      return _node(name, type, height, () {
        final at = index();
        return choices[at < 1 ? 0 : (at >= last ? last : at.toInt())]();
      });
    }
    if (name.text == "if") {
      count(3);
      if (arguments[0].type != PresetType.number) {
        _fail(places[0], "The condition must be a number.");
      }
      if (arguments[1].type != arguments[2].type) {
        _fail(places[2], "Both choices must be numbers, or both colors.");
      }
      countDearest(1);
      final c = arguments[0].eval, a = arguments[1].eval;
      final b = arguments[2].eval;
      return _node(name, arguments[1].type, height, () => c() != 0 ? a() : b());
    }
    if (name.text == "mix" &&
        arguments.length == 3 &&
        arguments[0].type == PresetType.color) {
      if (arguments[1].type != PresetType.color) {
        _fail(places[1], '"mix" needs two colors or two numbers.');
      }
      if (arguments[2].type != PresetType.number) {
        _fail(places[2], '"mix" needs a number here.');
      }
      final a = arguments[0].eval, b = arguments[1].eval;
      final t = arguments[2].eval;
      return color(() => presetMixColors(a(), b(), t()));
    }

    final unary = _unary[name.text];
    if (unary != null) {
      final x = numbers(1)[0];
      return number(() => presetSafe(unary(x())));
    }

    final audio = memory.audio;
    switch (name.text) {
      case "atan2":
        final [y, x] = numbers(2);
        return number(() => atan2(y(), x()));
      case "pow":
        final [a, b] = numbers(2);
        return number(() => presetSafe(pow(a(), b()).toDouble()));
      case "min":
        final [a, b] = numbers(2);
        return number(() {
          final x = a(), y = b();
          return x < y ? x : y;
        });
      case "max":
        final [a, b] = numbers(2);
        return number(() {
          final x = a(), y = b();
          return x > y ? x : y;
        });
      case "step":
        final [edge, a] = numbers(2);
        return number(() {
          final e = edge();
          return a() < e ? 0 : 1;
        });
      case "clamp":
        final [a, low, high] = numbers(3);
        return number(() {
          var v = a();
          final lo = low(), hi = high();
          if (v < lo) v = lo;
          return v > hi ? hi : v;
        });
      case "mix":
        final [a, b, t] = numbers(3);
        return number(() {
          final x = a();
          return presetSafe(x + (b() - x) * t());
        });
      case "smoothstep":
        final [a, b, v] = numbers(3);
        return number(() {
          final from = a(), to = b();
          var t = presetSafe((v() - from) / (to - from));
          t = t < 0
              ? 0
              : t > 1
              ? 1
              : t;
          return t * t * (3 - 2 * t);
        });
      case "rand":
        numbers(0);
        final random = memory.random;
        return number(random.nextDouble);
      case "rgb":
        final [r, g, b] = numbers(3);
        return color(() => presetRgb(r(), g(), b()));
      case "hsv":
        final [h, s, v] = numbers(3);
        return color(() => presetHsv(h(), s(), v()));
      case "spec" || "specl" || "specr":
        final f = numbers(1)[0];
        final channel = _channel(name.text, "spec");
        return number(() => audio.spec(f(), channel));
      case "wave" || "wavel" || "waver":
        final p = numbers(1)[0];
        final channel = _channel(name.text, "wave");
        return number(() => audio.wave(p(), channel));
    }
    _fail(name, 'There is no function called "${name.text}".');
  }

  static int _channel(String name, String base) =>
      name == base ? -1 : (name.endsWith("l") ? 0 : 1);

  static final Map<String, double Function(double)> _unary = {
    "sin": sin,
    "cos": cos,
    "tan": tan,
    "asin": asin,
    "acos": acos,
    "atan": atan,
    "sqrt": sqrt,
    "exp": exp,
    "log": log,
    "abs": (x) => x.abs(),
    "sign": (x) => x.sign,
    "floor": (x) => x.floorToDouble(),
    "ceil": (x) => x.ceilToDouble(),
    "round": (x) => x.roundToDouble(),
    "fract": (x) => x - x.floorToDouble(),
  };

  /// The names of the functions.
  static final Set<String> functions = {
    ..._unary.keys,
    "atan2",
    "pow",
    "min",
    "max",
    "step",
    "clamp",
    "mix",
    "smoothstep",
    "if",
    "select",
    "rand",
    "rgb",
    "hsv",
    "spec",
    "specl",
    "specr",
    "wave",
    "wavel",
    "waver",
  };
}

/// `a % b`, with the sign of `b`.
double presetModulo(double a, double b) {
  if (b == 0) return 0;
  var result = presetSafe(a % b.abs());
  if (b < 0 && result != 0) result += b;
  return result;
}

double _unit(double v) => v < 0
    ? 0
    : v > 1
    ? 1
    : v;

double presetRgb(double r, double g, double b) =>
    (((_unit(r) * 255).round() << 16) |
            ((_unit(g) * 255).round() << 8) |
            (_unit(b) * 255).round())
        .toDouble();

double presetHsv(double h, double s, double v) {
  final sector = (h - h.floorToDouble()) * 6;
  final saturation = _unit(s), value = _unit(v);
  final index = sector.floor();
  final f = sector - index;
  final p = value * (1 - saturation);
  final q = value * (1 - saturation * f);
  final t = value * (1 - saturation * (1 - f));
  return switch (index % 6) {
    0 => presetRgb(value, t, p),
    1 => presetRgb(q, value, p),
    2 => presetRgb(p, value, t),
    3 => presetRgb(p, q, value),
    4 => presetRgb(t, p, value),
    _ => presetRgb(value, p, q),
  };
}

double presetMixColors(double a, double b, double t) {
  final amount = _unit(t);
  final x = a.toInt(), y = b.toInt();
  int part(int shift) {
    final from = x >> shift & 0xff, to = y >> shift & 0xff;
    return (from + (to - from) * amount).round() << shift;
  }

  return (part(16) | part(8) | part(0)).toDouble();
}
