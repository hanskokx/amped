import "dart:typed_data";

import "package:flutter/foundation.dart";

import "bitmap_document.dart";

/// What the drawing surface shows: the picture, the mask in gray, or the
/// picture with what the mask hides tinted red.
enum MaskView { picture, mask, overlay }

/// The layers of a picture picked together, and the one being renamed. It is
/// kept with the picture, so that the layer list and the menus act on the same.
class LayerPicks extends ChangeNotifier {
  /// The layers picked, by their pixels, which stay theirs as they move.
  final Set<Uint32List> picked = Set.identity();

  Object? _renaming;

  /// The group picked by its heading, by id; null for none.
  int? group;

  MaskView _view = MaskView.picture;

  /// How the active mask is looked at.
  MaskView get view => _view;

  set view(MaskView value) {
    if (value == _view) return;
    _view = value;
    notifyListeners();
  }

  /// A layer's pixels are [to] now, where they were [from]: what named it by
  /// them follows.
  void moved(Uint32List from, Uint32List to) {
    if (picked.remove(from)) picked.add(to);
    if (identical(_renaming, from)) _renaming = to;
  }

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
