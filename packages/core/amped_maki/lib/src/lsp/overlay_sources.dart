import "../source_provider.dart";

/// The files of the editor's open documents laid over [base]: a document that
/// is open is read from its buffer, whatever is on disk, and any other file
/// from [base].
class MakiOverlaySources implements MakiSourceProvider {
  MakiOverlaySources(this.base, {List<String>? fallbackDirectories})
    : _fallback = fallbackDirectories;

  final MakiSourceProvider base;
  final List<String>? _fallback;
  final Map<String, String> _open = {};

  /// Sets the buffer of [path].
  void open(String path, String text) => _open[base.key(path)] = text;

  /// Drops the buffer of [path], so the file is read from [base] again.
  void close(String path) => _open.remove(base.key(path));

  @override
  String? read(String path) => _open[base.key(path)] ?? base.read(path);

  @override
  String parent(String path) => base.parent(path);

  @override
  String join(String folder, String name) => base.join(folder, name);

  @override
  String key(String path) => base.key(path);

  @override
  List<String> enclosingBases(String includer, String name) =>
      base.enclosingBases(includer, name);

  @override
  List<String> get fallbackDirectories => _fallback ?? base.fallbackDirectories;
}
