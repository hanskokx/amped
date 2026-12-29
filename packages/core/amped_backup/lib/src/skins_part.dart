import "dart:convert";
import "dart:io";

import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:path/path.dart" as p;

import "archive.dart";
import "backup_settings.dart";
import "copy.dart";
import "part.dart";

/// The installed skins: all of them, only the one that is on, or none, as
/// [BackupSettings] says. It restores before the settings do, so that the
/// chosen skin stays when the backup's can't be shown here.
class SkinsPart extends BackupPart {
  SkinsPart(
    this.folder, {
    required this._store,
    required this.classicOnly,
  });

  static const String _name = "files/skins";

  /// Marks that the backup holds every skin, so restoring it replaces them.
  static const String _marker = ".present";

  static const String _activeKey = "amped.active_skin";

  final Directory folder;
  final KeyValueStore _store;

  /// Whether modern skins can't be shown, as on a phone.
  final bool classicOnly;

  @override
  Iterable<String> get files => [folder.path];

  @override
  Future<void> export(BackupWriter out) async {
    final settings = BackupSettings(_store);
    if (settings.allSkins) {
      out.bytes("$_name/$_marker", utf8.encode(""));
      await _add(out, folder);
    } else if (settings.currentSkin) {
      // A skin that ships with Amped is already wherever it is restored.
      final current = await _installed(_store.getString(_activeKey));
      if (current?.directory case final directory? when !current!.isBundled) {
        await _add(out, directory);
      }
    }
  }

  Future<void> _add(BackupWriter out, Directory from) async {
    if (!from.existsSync()) return;
    final found = from
        .listSync(recursive: true, followLinks: false)
        .whereType<File>();
    for (final file in found) {
      final relative = p.split(p.relative(file.path, from: folder.path));
      out.bytes("$_name/${relative.join("/")}", await file.readAsBytes());
    }
  }

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final replacing = input.bytes("$_name/$_marker") != null;
    // Unpacked beside the folder first, to see what is in it.
    final staged = Directory("${folder.path}.restoring");
    await deleteEntity(staged.path);
    await staged.create(recursive: true);
    for (final entry in input.names("$_name/")) {
      final relative = entry.substring(_name.length + 1);
      if (relative == _marker) continue;
      final file = File(p.joinAll([staged.path, ...relative.split("/")]));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(input.bytes(entry)!);
    }
    final incoming = await SkinRegistry.load(staged);
    if (classicOnly) {
      for (final skin in incoming.skins.where((skin) => skin.modern)) {
        await deleteEntity(skin.directory!.path);
      }
    }
    final kept = await _keep(input, context, incoming, replacing: replacing);

    if (replacing) {
      if (kept?.directory case final directory?) {
        final to = p.join(staged.path, p.basename(directory.path));
        if (!Directory(to).existsSync()) {
          await copyEntity(directory.path, to);
        }
      }
      await deleteEntity(folder.path);
      await staged.rename(folder.path);
      return;
    }
    await folder.create(recursive: true);
    for (final skin in staged.listSync()) {
      final to = p.join(folder.path, p.basename(skin.path));
      await deleteEntity(to);
      await skin.rename(to);
    }
    await staged.delete(recursive: true);
  }

  /// When the skin the backup has on won't be available here, asks for the
  /// choice made here to stay, and returns the skin it names.
  Future<SkinInfo?> _keep(
    BackupReader input,
    RestoreContext context,
    SkinRegistry incoming, {
    required bool replacing,
  }) async {
    final settings = input.json("settings.json");
    final wanted = switch (settings) {
      {_activeKey: {"value": final String name}} => name,
      _ => null,
    };
    if (wanted == null) return null;
    final brought = incoming.byName(wanted);
    if (brought != null && (!classicOnly || !brought.modern)) return null;
    final here = await _installed(wanted);
    if (here != null &&
        (!classicOnly || !here.modern) &&
        (!replacing || here.isBundled)) {
      return null;
    }
    context.keep.add(_activeKey);
    return _installed(_store.getString(_activeKey));
  }

  /// The installed skin called [name], when there is one.
  Future<SkinInfo?> _installed(String? name) async {
    if (name == null) return null;
    // Loading a registry creates its folder.
    if (!folder.existsSync()) return null;
    return (await SkinRegistry.load(folder)).byName(name);
  }
}
