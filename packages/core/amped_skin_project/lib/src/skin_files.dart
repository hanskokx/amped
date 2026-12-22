import "dart:async";
import "dart:convert";
import "dart:typed_data";

/// What happened to a file of a [SkinFiles].
enum SkinFileChangeKind { added, changed, removed }

/// A change to one file.
class SkinFileChange {
  const SkinFileChange(this.path, this.kind);

  final String path;
  final SkinFileChangeKind kind;

  @override
  String toString() => "$kind $path";
}

/// The files of a skin: a path (`/`-separated, relative to the skin's root)
/// to bytes, held in memory.
///
/// Paths are matched without regard to case, as the skins were made on a
/// system that does, and keep the case they were written with. A path is
/// cleaned on the way in: backslashes become `/`, `.` and empty parts go, `..`
/// pops a folder, and a path that would leave the root is refused.
class SkinFiles {
  SkinFiles([Map<String, List<int>> files = const {}]) {
    for (final entry in files.entries) {
      write(entry.key, entry.value);
    }
  }

  // Lower-cased path to the name it is kept under, its bytes and the time it
  // was written.
  final Map<String, (String, Uint8List, DateTime)> _files = {};
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  final StreamController<SkinFileChange> _changes =
      StreamController<SkinFileChange>.broadcast(sync: true);

  /// Every change, as it is made.
  Stream<SkinFileChange> get changes => _changes.stream;

  /// How many changes have been made. A view that has shown revision `n`
  /// is out of date when this is not `n`.
  int get revision => _revision;
  int _revision = 0;

  /// [path] as this class keeps it, or null when it leaves the root or names
  /// nothing.
  static String? normalize(String path) {
    final parts = <String>[];
    for (final part in path.replaceAll("\\", "/").split("/")) {
      if (part.isEmpty || part == ".") continue;
      if (part == "..") {
        if (parts.isEmpty) return null;
        parts.removeLast();
      } else {
        parts.add(part);
      }
    }
    return parts.isEmpty ? null : parts.join("/");
  }

  /// The paths, sorted, as they were written.
  List<String> get paths =>
      [for (final (name, _, _) in _files.values) name]..sort(_compare);

  int get length => _files.length;

  bool exists(String path) => _files.containsKey(_key(path));

  /// The bytes at [path], or null.
  Uint8List? read(String path) => _files[_key(path)]?.$2;

  /// When the file was written, or null when there is no such file. A file
  /// written here is always later than every one written before it; one
  /// opened from a folder or an archive keeps the time it had there.
  DateTime? modified(String path) => _files[_key(path)]?.$3;

  /// The file as text: UTF-8, or else Latin-1, which old skins' text is in.
  String? readText(String path) {
    final bytes = read(path);
    if (bytes == null) return null;
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  /// The path [path] is kept under (its own case), or null when there is no
  /// such file.
  String? resolve(String path) => _files[_key(path)]?.$1;

  /// The paths directly in the folder [folder] (`""` for the root), and the
  /// names of the folders in it.
  ({List<String> files, List<String> folders}) list([String folder = ""]) {
    final base = folder.isEmpty ? "" : "${normalize(folder) ?? ""}/";
    final files = <String>[];
    final folders = <String>{};
    for (final path in paths) {
      if (!path.toLowerCase().startsWith(base.toLowerCase())) continue;
      final rest = path.substring(base.length);
      final cut = rest.indexOf("/");
      if (cut < 0) {
        files.add(path);
      } else {
        folders.add(rest.substring(0, cut));
      }
    }
    return (files: files, folders: folders.toList()..sort(_compare));
  }

  /// Puts [bytes] at [path], replacing what is there, and returns the path as
  /// kept. A path that leaves the root is refused with an [ArgumentError].
  /// [modified] is the file's time when it comes from somewhere else.
  String write(String path, List<int> bytes, {DateTime? modified}) {
    final clean = normalize(path);
    if (clean == null) throw ArgumentError.value(path, "path", "not a path");
    final key = clean.toLowerCase();
    final old = _files[key];
    // Writing over a file keeps the name it already has, so a change of
    // contents does not rename it.
    final name = old?.$1 ?? clean;
    _files[key] = (name, Uint8List.fromList(bytes), modified ?? _now());
    _note(
      name,
      old == null ? SkinFileChangeKind.added : SkinFileChangeKind.changed,
    );
    return name;
  }

  /// Puts [text] at [path] as UTF-8.
  String writeText(String path, String text) => write(path, utf8.encode(text));

  /// Removes the file, and says whether there was one.
  bool remove(String path) {
    final removed = _files.remove(_key(path));
    if (removed == null) return false;
    _note(removed.$1, SkinFileChangeKind.removed);
    return true;
  }

  /// Gives the file a new path. False when there is no file or the new path
  /// is taken by another one.
  bool rename(String from, String to) {
    final old = _files[_key(from)];
    final clean = normalize(to);
    if (old == null || clean == null) return false;
    final taken = _files[clean.toLowerCase()];
    if (taken != null && clean.toLowerCase() != _key(from)) return false;
    _files.remove(_key(from));
    _note(old.$1, SkinFileChangeKind.removed);
    _files[clean.toLowerCase()] = (clean, old.$2, old.$3);
    _note(clean, SkinFileChangeKind.added);
    return true;
  }

  /// A copy with its own files and no listeners.
  SkinFiles copy() {
    final copy = SkinFiles();
    for (final file in _files.values) {
      copy._files[file.$1.toLowerCase()] = file;
    }
    copy._last = _last;
    return copy;
  }

  // The time now, moved on when the clock has not.
  DateTime _now() {
    final now = DateTime.now();
    return _last = now.isAfter(_last)
        ? now
        : _last.add(const Duration(microseconds: 1));
  }

  void _note(String path, SkinFileChangeKind kind) {
    _revision++;
    _changes.add(SkinFileChange(path, kind));
  }

  Future<void> dispose() => _changes.close();

  static String _key(String path) =>
      (normalize(path) ?? "\u0000").toLowerCase();

  static int _compare(String a, String b) {
    final c = a.toLowerCase().compareTo(b.toLowerCase());
    return c != 0 ? c : a.compareTo(b);
  }
}
