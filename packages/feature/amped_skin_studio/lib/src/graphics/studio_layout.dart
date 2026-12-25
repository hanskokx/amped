import "dart:async";
import "dart:convert";

import "package:amped_storage/amped_storage.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter/foundation.dart";

/// Where the drawing editor's toolbars and panels are and which panels are
/// closed, kept in the settings.
class StudioLayout extends ChangeNotifier {
  StudioLayout(this._store) {
    final saved = _read(_store.getString(storeKey));
    if (saved case {"places": final Map<String, Object?> places}) {
      _places.addAll(places);
    }
    if (saved case {"closed": final List<Object?> closed}) {
      _closed.addAll(closed.whereType<String>());
    }
    if (saved case {"on": final List<Object?> on}) {
      _on.addAll(on.whereType<String>());
    }
  }

  static const String storeKey = "amped.skin_studio.layout";

  final KeyValueStore _store;
  final Map<String, Object?> _places = {};
  final Set<String> _closed = {};

  final Set<String> _on = {};

  static Object? _read(String? text) {
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  /// Where [id] was left, or [initial].
  DockableToolbarPlacement placementOf(
    String id,
    DockableToolbarPlacement initial,
  ) => DockableToolbarPlacement.fromJson(_places[id]) ?? initial;

  void place(String id, DockableToolbarPlacement placement) {
    final json = placement.toJson();
    if (mapEquals(_places[id] as Map<String, Object?>?, json)) return;
    _places[id] = json;
    _save();
  }

  bool isOpen(String id) => !_closed.contains(id);

  void setOpen(String id, {required bool open}) {
    if (open ? !_closed.remove(id) : !_closed.add(id)) return;
    _save();
    notifyListeners();
  }

  /// Whether the switch [id], off until turned on, is on.
  bool isOn(String id) => _on.contains(id);

  void setOn(String id, {required bool on}) {
    if (on ? !_on.add(id) : !_on.remove(id)) return;
    _save();
    notifyListeners();
  }

  void _save() => unawaited(
    _store.setString(
      storeKey,
      jsonEncode({
        "places": _places,
        "closed": _closed.toList(),
        "on": _on.toList(),
      }),
    ),
  );
}
