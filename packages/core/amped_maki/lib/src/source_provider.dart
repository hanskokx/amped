/// Where the compiler reads source from: the files of a folder, or a set of
/// texts held in memory (the studio's open project, a test).
///
/// Paths are as a script writes them in an include, resolved against the
/// including file. A provider decides what a path means; the compiler only
/// asks for text and for the places to look.
abstract interface class MakiSourceProvider {
  /// The text at [path], or null when there is no such file.
  String? read(String path);

  /// The folder [path] is in.
  String parent(String path);

  /// Joins [folder] and the relative [name] of an include.
  String join(String folder, String name);

  /// A key that is the same for every spelling of one file, so a file is
  /// read once however it is reached.
  String key(String path);

  /// The folders an include named `scripts/helper.mi` can be relative to
  /// when the including file is itself inside a folder called `scripts`: the
  /// folder that holds that one. Only a folder above [includer] whose name is
  /// the include's first segment counts.
  List<String> enclosingBases(String includer, String name);

  /// Folders searched after the include directories the caller gives, such as
  /// the ones named by the `MAKI_INCLUDE` environment variable.
  List<String> get fallbackDirectories;
}

/// Sources held in memory, keyed by path with `/` separators.
///
/// A path is normalized the way a file system would: `.` and empty segments
/// go and `..` pops. Names compare as written, except that the include
/// lookup of the compiler is not case sensitive for the built-in headers.
class MakiMemorySources implements MakiSourceProvider {
  MakiMemorySources(Map<String, String> files)
    : _files = {for (final e in files.entries) _normalize(e.key): e.value};

  final Map<String, String> _files;

  /// The paths held.
  Iterable<String> get paths => _files.keys;

  @override
  String? read(String path) => _files[_normalize(path)];

  @override
  String parent(String path) {
    final normal = _normalize(path);
    final cut = normal.lastIndexOf("/");
    return cut < 0 ? "" : normal.substring(0, cut);
  }

  @override
  String join(String folder, String name) =>
      _normalize(folder.isEmpty ? name : "$folder/$name");

  @override
  String key(String path) => _normalize(path);

  @override
  List<String> enclosingBases(String includer, String name) {
    final segments = name.replaceAll("\\", "/").split("/");
    if (segments.length < 2 ||
        segments.first == "." ||
        segments.first == "..") {
      return const [];
    }
    final first = segments.first.toLowerCase();
    final folders = parent(includer).split("/");
    final bases = <String>[];
    for (var i = folders.length; i > 0; i--) {
      if (folders[i - 1].toLowerCase() == first) {
        bases.add(folders.sublist(0, i - 1).join("/"));
      }
    }
    return bases;
  }

  @override
  List<String> get fallbackDirectories => const [];

  static String _normalize(String path) {
    final out = <String>[];
    for (final part in path.replaceAll("\\", "/").split("/")) {
      if (part.isEmpty || part == ".") continue;
      if (part == ".." && out.isNotEmpty && out.last != "..") {
        out.removeLast();
      } else {
        out.add(part);
      }
    }
    return out.join("/");
  }
}
