import "package:path/path.dart" as p;

/// Amped's own folder differs between machines, and on iOS between installs,
/// so paths inside it travel relative to it.
class PortablePaths {
  PortablePaths(this.support, {p.Context? context})
    : _context = context ?? p.context;

  static const String _token = "{support}";

  final String support;
  final p.Context _context;

  /// [value] with this machine's folder taken out, for the backup.
  String pack(String value) {
    if (!value.startsWith(support)) return value;
    final rest = value.substring(support.length);
    if (rest.isEmpty) return _token;
    if (!rest.startsWith("/") && !rest.startsWith(r"\")) return value;
    return "$_token${rest.replaceAll(r"\", "/")}";
  }

  /// [value] from a backup, in this machine's folder.
  String unpack(String value) {
    if (value == _token) return support;
    if (!value.startsWith("$_token/")) return value;
    return _context.joinAll([
      support,
      ...value.substring(_token.length + 1).split("/"),
    ]);
  }
}
