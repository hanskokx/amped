import "dart:convert";
import "dart:io";

import "log_entry.dart";

/// What one run of the app logged.
class LogRun {
  /// A run that logged [entries].
  const LogRun({required this.entries, required this.endedCleanly});

  /// The entries that are left of it, oldest first.
  final List<LogEntry> entries;

  /// Whether it was marked clean when it ended. One that was not crashed or was
  /// killed, and neither is one whose log stopped before the mark because it
  /// could not be written, as on a full disk.
  final bool endedCleanly;
}

/// The log of one run on disk, which outlives the process however it ends:
/// each line is handed to the system before [add] returns.
///
/// A folder holds, for each writer, the current run and the one before. A run
/// is two files, `<writer>.current.a.log` and `.b.log`; when one is full, the
/// older one is started over. The first line of each says which run it is of,
/// so that files left by a start that died half way are told apart.
///
/// Two that write one run would destroy each other's lines, so `<writer>.lock`
/// is locked from [open] to [close], and [open] throws while another process
/// holds it. The system lets go of the lock when the process ends, however it
/// ends.
///
/// A process must use one [LogFile] per writer at most, over all its isolates,
/// and `FileLog` sees to that. The lock does not: on Windows it holds back the
/// same process too, but elsewhere it belongs to the process as a whole. There
/// [open] succeeds while the process has the log open already, and closing any
/// of its files for that writer lets go of the lock for all of them. So the
/// lock is lost when a log that was replaced is closed, and when [open] fails
/// after it opened the lock file: the older log goes on without one.
///
/// [open], [add] and the marks throw a [FileSystemException] when the folder
/// can't be written or the disk is full.
class LogFile {
  LogFile._(
    this._directory,
    this._writer,
    this._halfBytes,
    this._run,
    this._lock,
  ) : _file = _fileFor(_directory, _writer, _current, _halves.first).openSync(
        mode: FileMode.write,
      );

  /// Starts a new run of [writer], one of `app` and `background`, in
  /// [directory], which is made when it is missing. The run before becomes the
  /// previous one, unless it wrote nothing. Every older log of [writer] is
  /// deleted, and so is any file of no known writer. The run takes up to
  /// [maxBytes].
  factory LogFile.open(
    Directory directory, {
    required String writer,
    int maxBytes = 2 * 1024 * 1024,
  }) {
    if (!_writers.contains(writer)) {
      throw ArgumentError.value(writer, "writer", "is not one of $_writers");
    }
    directory.createSync(recursive: true);
    final RandomAccessFile lock = File(
      "${directory.path}/${_lockName(writer)}",
    ).openSync(mode: FileMode.append);
    try {
      // Throws at once when another process has it.
      lock.lockSync();
      final int run = _nextRun(directory, writer);
      _rotate(directory, writer);
      _deleteStrays(directory, writer);
      return LogFile._(directory, writer, maxBytes ~/ 2, run, lock);
      // code-rules: allowed (it is thrown on; FileLog.open makes a Result of it)
    } on Object {
      lock.closeSync();
      rethrow;
    }
  }

  static const Set<String> _writers = {"app", "background"};
  static const String _current = "current";
  static const String _previous = "previous";
  static const List<String> _halves = ["a", "b"];

  /// The most characters of each part of an entry that is too large for a file
  /// with [LogEntry.maxLength].
  static const int _shortLength = 2000;

  final Directory _directory;
  final String _writer;
  final int _halfBytes;
  final int _run;

  /// Holds the lock while it is open.
  final RandomAccessFile _lock;

  RandomAccessFile _file;
  int _size = 0;

  /// How many files this run has started before the one it writes to.
  int _part = 0;

  bool _clean = false;

  /// Writes [entry], with its long texts cut. One that is too large for the
  /// file even so is left out.
  void add(LogEntry entry) {
    if (_write(entry.cut(LogEntry.maxLength).toJsonLine())) return;
    _write(entry.cut(_shortLength).toJsonLine());
  }

  /// Notes that the run may end here: if it does, it did not crash.
  void markClean() => _mark(clean: true);

  /// Takes back [markClean], for an app that goes on after all.
  void markRunning() => _mark(clean: false);

  /// Lets go of the file and the lock. Nothing can be written after it.
  void close() {
    try {
      _file.closeSync();
    } finally {
      _lock.closeSync();
    }
  }

  void _mark({required bool clean}) {
    _clean = clean;
    _write(_Part.mark(clean: clean));
  }

  /// Writes [line], in the other file when this one has no room for it.
  /// Returns whether it fits in a file at all.
  bool _write(String line) {
    final List<int> bytes = utf8.encode("$line\n");
    if (_header(_part + 1).length + bytes.length > _halfBytes) return false;
    if (_size > 0 && _size + bytes.length > _halfBytes) _startNextPart();
    // The first line goes in with the header, so a file has both or neither.
    final List<int> all = _size > 0 ? bytes : [..._header(_part), ...bytes];
    _file.writeFromSync(all);
    _size += all.length;
    return true;
  }

  List<int> _header(int part) =>
      utf8.encode("${_Part.header(run: _run, part: part, clean: _clean)}\n");

  void _startNextPart() {
    final int part = _part + 1;
    final RandomAccessFile next = _fileFor(
      _directory,
      _writer,
      _current,
      _halves[part % _halves.length],
    ).openSync(mode: FileMode.write);
    final RandomAccessFile full = _file;
    _file = next;
    _part = part;
    _size = 0;
    full.closeSync();
  }

  /// The run of [writer] before the current one, or null when there is none or
  /// it can't be read. Lines that were not written whole are left out.
  static LogRun? previousRun(Directory directory, {required String writer}) {
    final List<_Part> parts = [
      for (final String half in _halves)
        ?_Part.read(_fileFor(directory, writer, _previous, half)),
    ]..sort((a, b) => a.part.compareTo(b.part));
    if (parts.isEmpty) return null;
    final int run = _newest(parts.map((part) => part.run));
    parts.removeWhere((part) => part.run != run);
    return LogRun(
      entries: [for (final _Part part in parts) ...part.entries],
      endedCleanly: parts.last.clean,
    );
  }

  static String _lockName(String writer) => "$writer.lock";

  static File _fileFor(
    Directory directory,
    String writer,
    String run,
    String half,
  ) => File("${directory.path}/$writer.$run.$half.log");

  static int _newest(Iterable<int> runs) =>
      runs.fold(0, (newest, run) => run > newest ? run : newest);

  /// A number above that of every run of [writer] in [directory].
  static int _nextRun(Directory directory, String writer) =>
      1 +
      _newest([
        for (final String run in const [_current, _previous])
          for (final String half in _halves)
            _Part.runOf(_fileFor(directory, writer, run, half)),
      ]);

  /// Makes the current run of [writer] the previous one.
  ///
  /// The first half goes first, and replaces the older one in one step: when it
  /// can't be moved, nothing is lost. A start that died after it left a second
  /// half without a first, which still has to follow. An older second half that
  /// can't be deleted stays, and [previousRun] skips it by its run number.
  static void _rotate(Directory directory, String writer) {
    final [File first, File second] = [
      for (final String half in _halves)
        _fileFor(directory, writer, _current, half),
    ];
    final [File oldFirst, File oldSecond] = [
      for (final String half in _halves)
        _fileFor(directory, writer, _previous, half),
    ];
    final bool hasSecond = second.existsSync();
    final bool hasFirst =
        first.existsSync() && (hasSecond || first.lengthSync() > 0);
    if (hasFirst) first.renameSync(oldFirst.path);
    if (hasSecond) {
      second.renameSync(oldSecond.path);
    } else if (hasFirst && oldSecond.existsSync()) {
      _tryDelete(oldSecond);
    }
  }

  /// Deletes the files in [directory] that are neither one of [writer]'s own
  /// nor another writer's. One that can't be deleted is left for the next run.
  static void _deleteStrays(Directory directory, String writer) {
    final Set<String> own = {
      _lockName(writer),
      for (final String run in const [_current, _previous])
        for (final String half in _halves) "$writer.$run.$half.log",
    };
    for (final File file in directory.listSync().whereType<File>()) {
      final String name = file.uri.pathSegments.last;
      final String owner = name.split(".").first;
      if (own.contains(name)) continue;
      if (owner != writer && _writers.contains(owner)) continue;
      _tryDelete(file);
    }
  }

  /// Deletes [file], or leaves it for the next run when that fails.
  static void _tryDelete(File file) {
    try {
      file.deleteSync();
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      return;
    }
  }
}

/// One file of a run, read back. Beside entries it has lines that say whether
/// the run may end there; the first of them, the header, also says which run
/// and which part of it the file is.
class _Part {
  const _Part({
    required this.run,
    required this.part,
    required this.clean,
    required this.entries,
  });

  /// The number of the run; a later run has a higher one.
  final int run;

  /// How many files the run had started before this one.
  final int part;

  /// Whether the run was marked clean where the file ends.
  final bool clean;

  /// The entries in the file, oldest first.
  final List<LogEntry> entries;

  static const String _runKey = "run";
  static const String _partKey = "part";
  static const String _cleanKey = "clean";

  /// More than a header takes.
  static const int _headerBytes = 200;

  /// The first line of a file.
  static String header({
    required int run,
    required int part,
    required bool clean,
  }) => jsonEncode({_runKey: run, _partKey: part, _cleanKey: clean});

  /// The line that says whether the run may end there.
  static String mark({required bool clean}) => jsonEncode({_cleanKey: clean});

  /// What [file] holds, or null when it is missing, empty or can't be read.
  static _Part? read(File file) {
    final List<int> bytes;
    try {
      bytes = file.readAsBytesSync();
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      return null;
    }
    if (bytes.isEmpty) return null;
    int run = 0;
    int part = 0;
    bool clean = false;
    final List<LogEntry> entries = [];
    for (final String line in _lines(bytes)) {
      if (LogEntry.parse(line) case final LogEntry entry) {
        entries.add(entry);
      } else if (_decode(line) case {_cleanKey: final bool marked}) {
        clean = marked;
        if (_decode(line) case {
          _runKey: final int number,
          _partKey: final int index,
        }) {
          run = number;
          part = index;
        }
      }
    }
    return _Part(run: run, part: part, clean: clean, entries: entries);
  }

  /// The number of the run that [file] is of, or 0 when it doesn't say.
  static int runOf(File file) {
    final RandomAccessFile opened;
    try {
      opened = file.openSync();
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      return 0;
    }
    try {
      final String line =
          _lines(opened.readSync(_headerBytes)).firstOrNull ?? "";
      return switch (_decode(line)) {
        {_runKey: final int run} => run,
        _ => 0,
      };
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      return 0;
    } finally {
      opened.closeSync();
    }
  }

  /// The lines in [bytes], which may end in the middle of a letter.
  static List<String> _lines(List<int> bytes) =>
      const LineSplitter().convert(utf8.decode(bytes, allowMalformed: true));

  static Object? _decode(String line) {
    try {
      return jsonDecode(line);
      // code-rules: allowed (a line cut short by a crash is skipped)
    } on FormatException {
      return null;
    }
  }
}
