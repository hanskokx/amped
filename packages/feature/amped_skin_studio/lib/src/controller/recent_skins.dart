import "dart:convert";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_storage/amped_storage.dart";

/// A skin that was opened or saved: where it is and what kind it was then.
class RecentSkin {
  const RecentSkin({required this.path, required this.kind});

  final String path;
  final SkinKind kind;

  /// The file or folder's own name.
  String get name => path.substring(_cut + 1);

  /// The folder it is in; empty when [path] names none.
  String get folder => _cut < 0 ? "" : path.substring(0, _cut);

  int get _cut => path.lastIndexOf(RegExp(r"[/\\]"));
}

/// The skins the studio had lately, the latest first, kept in the settings.
class RecentSkins {
  const RecentSkins(this.store);

  final KeyValueStore store;

  static const String storeKey = "amped.skin_studio.recent";
  static const int limit = 10;

  /// The list; an entry that cannot be read is left out.
  List<RecentSkin> get all => [
    for (final entry in store.getStringList(storeKey) ?? const <String>[])
      ?_read(entry),
  ];

  /// Puts [skin] first, in place of an entry for the same path.
  Future<void> add(RecentSkin skin) => _write([
    skin,
    ...all.where((e) => e.path != skin.path).take(limit - 1),
  ]);

  Future<void> remove(String path) =>
      _write(all.where((e) => e.path != path).toList());

  Future<void> _write(List<RecentSkin> skins) => store.setStringList(storeKey, [
    for (final skin in skins)
      jsonEncode({"path": skin.path, "kind": skin.kind.name}),
  ]);

  static RecentSkin? _read(String entry) {
    try {
      if (jsonDecode(entry) case {
        "path": final String path,
        "kind": final String kind,
      }) {
        final known = SkinKind.values.asNameMap()[kind];
        if (known != null) return RecentSkin(path: path, kind: known);
      }
    } on FormatException {
      // Not an entry.
    }
    return null;
  }
}
