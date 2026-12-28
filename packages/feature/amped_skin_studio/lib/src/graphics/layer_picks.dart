import "dart:typed_data";

import "package:flutter/foundation.dart";

import "bitmap_document.dart";

/// The layers of a picture picked together, and the one being renamed. It is
/// kept with the picture, so that the layer list and the menus act on the same.
class LayerPicks extends ChangeNotifier {
  /// The layers picked, by their pixels, which stay theirs as they move.
  final Set<Uint32List> picked = Set.identity();

  Object? _renaming;

  /// The group picked by its heading, by id; null for none.
  int? group;

  /// What is being renamed: a layer's pixels or a group's id.
  Object? get renaming => _renaming;

  set renaming(Object? value) {
    if (value == _renaming) return;
    _renaming = value;
    notifyListeners();
  }

  /// Drops the renaming without a word, for a list that is going away.
  void forgetRenaming() => _renaming = null;

  /// Says that [picked] was changed, for the menus to follow.
  void changed() => notifyListeners();

  /// The group that commands on a group act on: the one picked, or else the
  /// one the active layer is in most closely.
  LayerGroup? groupOf(BitmapDocument document) {
    final groups = groupsOf(document.layers[document.active]);
    if (groups.isEmpty) return null;
    return groups.lastWhere((g) => g.id == group, orElse: () => groups.last);
  }

  /// The layers picked, or the active one alone.
  List<int> chosen(BitmapDocument document) {
    final chosen = [
      for (final (i, layer) in document.layers.indexed)
        if (picked.contains(layer.pixels)) i,
    ];
    return chosen.isEmpty ? [document.active] : chosen;
  }
}
