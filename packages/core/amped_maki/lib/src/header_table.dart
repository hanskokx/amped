import "maki_class_info.dart";

/// Collects the `extern` lines of Wasabi `.mi` headers into a class table.
///
/// The headers are the definition of the script API, so the compiler builds
/// its table from the ones a script includes; a newer header just works. The
/// table built in (`makiClasses`) is only for scripts that include none.
///
/// Like the headers themselves, it reads one declaration per line:
///
///     extern class @{GUID}@ Parent [_predecl] [&]Name;
///     extern [Returns] Class.member(Type name, ...);
class HeaderTable {
  static final RegExp _classLine = RegExp(
    r"^\s*(?:deprecated\s+)?extern\s+class\s+(.*?);",
  );
  static final RegExp _memberLine = RegExp(
    r"^\s*(?:deprecated\s+)?extern\s+(?:(\w+)\s+)?(\w+)\s*\.\s*(\w+)\s*\(([^)]*)\)",
  );
  static final RegExp _guid = RegExp(r"@\{([0-9A-Fa-f-]+)\}@");

  final Map<String, ({String name, String guid, String? parent})> _classes = {};
  final Map<String, Map<String, MakiMemberInfo>> _members = {};

  /// Whether no `extern` line has been seen.
  bool get isEmpty => _classes.isEmpty && _members.isEmpty;

  /// Reads [raw], a line of a header; lines that are not `extern` are
  /// ignored.
  void addLine(String raw) {
    final line = raw.split("//").first;
    final c = _classLine.firstMatch(line);
    if (c != null) {
      final guids = _guid
          .allMatches(c[1]!)
          .map((m) => m[1]!.toLowerCase())
          .toList();
      final words = c[1]!
          .replaceAll(RegExp(r"@\{[^}]*\}@"), " ")
          .split(RegExp(r"\s+"))
          .where((w) => w.isNotEmpty && w != "_predecl")
          .map((w) => w.replaceAll("&", ""))
          .toList();
      if (guids.isEmpty || words.isEmpty) return;
      final name = words.last;
      final parent = words.length > 1 ? words[words.length - 2] : null;
      _classes[name.toLowerCase()] = (
        name: name,
        guid: guids.first,
        parent: parent == null || parent == name ? null : parent.toLowerCase(),
      );
      return;
    }
    final m = _memberLine.firstMatch(line);
    if (m == null) return;
    final params = m[4]!.trim();
    // Each parameter's type: the first word of "Type name".
    final types = params.isEmpty || params == "void"
        ? <String>[]
        : [
            for (final param in params.split(","))
              param.trim().split(RegExp(r"\s+")).first.toLowerCase(),
          ];
    final returns = m[1] == null || m[1] == "extern"
        ? null
        : m[1]!.toLowerCase();
    (_members[m[2]!.toLowerCase()] ??= {})[m[3]!.toLowerCase()] =
        MakiMemberInfo(m[3]!, types, returns);
  }

  /// The table of what was read. Members of a class no `extern class` line
  /// declared are left out.
  Map<String, MakiClassInfo> build() => {
    for (final MapEntry(:key, :value) in _classes.entries)
      key: MakiClassInfo(
        name: value.name,
        guid: value.guid,
        parent: value.parent,
        members: _members[key] ?? const {},
      ),
  };
}
