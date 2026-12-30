import "dart:collection";

import "log_entry.dart";
import "log_file.dart";
import "report_redactor.dart";

/// Builds the text of a bug report: Markdown for a public issue, with the log
/// in a code block and everything private taken out of it.
abstract final class LogReport {
  /// The most characters the run before gets when it was marked clean.
  static const int _cleanShare = 15000;

  /// How many of the last entries of a run that crashed go before all others.
  static const int _crashTail = 100;

  /// Opens and closes the block the log is in. GitHub reads it as such on its
  /// own, and as text inside the block of backticks that the issue form has.
  static const String _fence = "~~~~";

  /// A report that says [environment] as it is, then what [previous], the run
  /// before, and [current], this run, logged.
  ///
  /// It has at most [maxCharacters], if [environment] leaves room for that.
  /// When the entries need more, the last ones of a run that crashed are kept
  /// first, then those above debug, then debug ones, and the newest first
  /// among each. A [previous] that was marked clean gets at most 15,000.
  ///
  /// Only the entries that may fit are redacted, so it is fast on a long log.
  static String build({
    required String environment,
    required List<LogEntry> current,
    LogRun? previous,
    int maxCharacters = 60000,
  }) {
    final String opening = "**Environment**\n$environment\n\n$_fence\n";
    const String closing = "$_fence\n";
    final _Space space = _Space(
      maxCharacters - opening.length - closing.length,
    );
    final ReportRedactor redactor = ReportRedactor();
    final _RunText? before = previous == null
        ? null
        : _RunText(
            previous.endedCleanly
                ? "Previous run (ended, or stopped in the background)"
                : "Previous run (did not end cleanly (crashed or was killed))",
            previous.entries,
            redactor,
            previous.endedCleanly ? space.share(_cleanShare) : space,
          );
    final _RunText now = _RunText("This run", current, redactor, space);

    if (previous != null && !previous.endedCleanly) {
      before?.keep((_) => true, most: _crashTail);
    }
    // The run that ended cleanly has its own share, which this run would
    // otherwise fill. The rest of one that crashed is older than this run.
    final List<_RunText> order = previous?.endedCleanly ?? false
        ? [?before, now]
        : [now, ?before];
    for (final _RunText run in order) {
      run.keep((entry) => !_isDebug(entry));
    }
    for (final _RunText run in order) {
      run.keep(_isDebug);
    }
    return [
      opening,
      if (before != null) "$before\n",
      now,
      closing,
    ].join();
  }

  /// The log in [report], which [build] made, without the environment.
  static String logOf(String report) => report.split("$_fence\n")[1];

  static bool _isDebug(LogEntry entry) =>
      const {"all", "trace", "debug"}.contains(entry.level);
}

/// How many characters may still be added to a report, or to a part of it.
class _Space {
  _Space(this._left, [this._whole]);

  int _left;

  /// What this is a share of, if anything.
  final _Space? _whole;

  /// Whether something did not fit. Nothing is added after that, so that no
  /// entry stays when a more important one had to go.
  bool _full = false;

  /// At most [size] characters of this space.
  _Space share(int size) => _Space(size, this);

  bool get isFull => _full || (_whole?.isFull ?? false);

  /// Uses [size] characters, or returns false when they are not left.
  bool take(int size) {
    if (isFull) return false;
    if (size > _left) {
      _full = true;
      return false;
    }
    if (!(_whole?.take(size) ?? true)) return false;
    _left -= size;
    return true;
  }
}

/// The text of one run in a report: a title, and the entries that were kept.
class _RunText {
  _RunText(this._title, this._entries, this._redactor, this._space) {
    // Taken now, so that both runs are named however long one of them is.
    _space.take(_title.length + _leftOut(_entries.length).length + 3);
  }

  /// How often a line that does not follow itself is shown.
  static const int _mostAlike = 20;

  final String _title;
  final List<LogEntry> _entries;
  final ReportRedactor _redactor;
  final _Space _space;

  /// The lines kept, by the index of the oldest entry in each.
  final SplayTreeMap<int, _Line> _lines = SplayTreeMap<int, _Line>();

  /// How many lines kept say the same, and where the oldest of them is in
  /// [_lines], by what they say.
  final Map<String, ({int count, int oldest})> _alike = {};

  /// The text of each entry that was needed, by what it was made from.
  final Map<String, String> _texts = {};

  /// How many entries are in a line or counted by one.
  int _shown = 0;

  /// Where the unbroken end of the run that is already added starts.
  late int _end = _entries.length;

  /// Adds the entries that [wanted] accepts, from the newest back, until there
  /// is no space or [most] lines were added. What is added with [most] is the
  /// end of the run, and a later call goes on before it, so [wanted] must then
  /// accept every entry.
  void keep(bool Function(LogEntry entry) wanted, {int? most}) {
    int added = 0;
    for (int index = _end - 1; index >= 0; index--) {
      if (_space.isFull) return;
      final LogEntry entry = _entries[index];
      if (!wanted(entry)) continue;
      final String text = _textOf(entry);
      final _Line? next = _lines[index + 1];
      final ({int count, int oldest})? alike = _alike[text];
      if (next != null && next.text == text) {
        if (!_replace(index + 1, index, next.repeated(entry.time))) return;
        _alike[text] = (count: alike!.count, oldest: index);
      } else if (alike != null && alike.count == _mostAlike) {
        final int oldest = alike.oldest;
        if (!_replace(oldest, oldest, _lines[oldest]!.withEarlier())) return;
      } else {
        if (added == most) return;
        final _Line line = _Line(entry.time, text);
        if (!_space.take(line.length)) return;
        _lines[index] = line;
        _alike[text] = (count: (alike?.count ?? 0) + 1, oldest: index);
        added++;
      }
      _shown++;
      if (most != null) _end = index;
    }
  }

  /// Puts [line] at [to] in place of the one at [from], or returns false when
  /// there is no space for what it is longer.
  bool _replace(int from, int to, _Line line) {
    if (!_space.take(line.length - _lines[from]!.length)) return false;
    _lines
      ..remove(from)
      ..[to] = line;
    return true;
  }

  /// What the report says about [entry], apart from when it was.
  String _textOf(LogEntry entry) => _texts.putIfAbsent(
    [
      entry.level,
      entry.message,
      entry.metadata,
      entry.stackTrace,
    ].join("\n"),
    () => _Line.compose(entry, _redactor),
  );

  static String _leftOut(int count) => "[$count entries left out]\n";

  @override
  String toString() {
    final int missing = _entries.length - _shown;
    return [
      "$_title\n",
      if (_entries.isEmpty) "(empty)\n",
      if (missing > 0) _leftOut(missing),
      ..._lines.values,
    ].join();
  }
}

/// One line of a report, with those that belong to it, such as stack frames,
/// indented below. It stands for each entry in a row that says the same.
class _Line {
  _Line(DateTime time, String text) : this._(time, time, text, 1, 0);

  const _Line._(
    this._first,
    this._last,
    this.text,
    this._count,
    this._earlier,
  );

  /// The most characters an entry gets, so that a few with a long stack trace
  /// do not take all the space.
  static const int _maxLength = 4000;

  static final RegExp _breaks = RegExp(r"[\r\n]+");
  static final RegExp _space = RegExp(r"\s");

  /// What would end the block of code that the log is in.
  static final RegExp _fences = RegExp("`{3,}|~{3,}");

  /// What it says, without the time.
  final String text;

  final DateTime _first;
  final DateTime _last;
  final int _count;

  /// How many older entries that say the same are left out.
  final int _earlier;

  /// This line for one more entry, an older one, from [time].
  _Line repeated(DateTime time) =>
      _Line._(time, _last, text, _count + 1, _earlier);

  /// This line with one more older entry left out.
  _Line withEarlier() => _Line._(_first, _last, text, _count, _earlier + 1);

  /// How long [toString] is.
  int get length => _time(_first).length + 1 + text.length + _note.length + 1;

  String get _note => [
    if (_count > 1) " (repeated $_count times) until ${_time(_last)}",
    if (_earlier > 0) " ($_earlier earlier ones left out)",
  ].join();

  @override
  String toString() {
    final int end = text.indexOf("\n");
    final String head = end < 0 ? text : text.substring(0, end);
    return "${_time(_first)} $head$_note${text.substring(head.length)}\n";
  }

  /// The month, day and time of day of [time].
  static String _time(DateTime time) =>
      time.toIso8601String().substring(5, 23).replaceFirst("T", " ");

  /// What [entry] says, without anything private. Each part is redacted on its
  /// own: what one of them quotes must not hide another.
  static String compose(LogEntry entry, ReportRedactor redactor) {
    final Map<String, Object?> metadata = redactor.metadata({
      for (final MapEntry(:key, :value) in entry.metadata.entries)
        if (key != "filenameAndLineNumber") key: value,
    });
    final Object? module = metadata.remove("module");
    final Object? method = metadata.remove("method");
    final String where = [
      if (module != null) "[$module]",
      if (method != null) "[$method]",
    ].join();
    final String line = [
      entry.level.toUpperCase(),
      if (where.isNotEmpty) where,
      redactor.text(entry.message),
      for (final MapEntry(:key, :value) in metadata.entries)
        "$key=${_quoted("$value")}",
    ].join(" ");
    final String? stackTrace = entry.stackTrace;
    final String all = [
      line,
      if (stackTrace != null) redactor.text(stackTrace),
    ].join("\n").trimRight();
    final String cut = all.length <= _maxLength
        ? all
        : "${all.substring(0, _maxLength)}…";
    return cut.replaceAll(_fences, "'''").replaceAll(_breaks, "\n    ");
  }

  static String _quoted(String value) =>
      value.isEmpty || value.contains(_space) ? '"$value"' : value;
}
