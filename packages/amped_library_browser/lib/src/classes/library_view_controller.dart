/// What the owner of a library view can ask of it from outside, as from a
/// menu it shows itself.
class LibraryViewController {
  void Function(int id)? _rename;

  /// Turns the row of the saved playlist [id] into a field for its new name,
  /// in the list of playlists (by touch).
  void renamePlaylist(int id) => _rename?.call(id);
}

/// The part of the view that hears of what its [LibraryViewController] is
/// asked.
extension LibraryViewControllerAttach on LibraryViewController {
  // ignore: use_setters_to_change_properties
  void attach(void Function(int id)? rename) => _rename = rename;
}
