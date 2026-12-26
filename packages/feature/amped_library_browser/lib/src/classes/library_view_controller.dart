/// What the owner of a library view can ask of it from outside, as from a
/// menu it shows itself.
class LibraryViewController {
  void Function(int id)? _rename;
  bool Function(String path)? _showDetails;

  /// Turns the row of the saved playlist [id] into a field for its new name,
  /// in the list of playlists (by touch).
  void renamePlaylist(int id) => _rename?.call(id);

  /// Selects the episode at [path] and opens its Details: the sheet on a
  /// phone, else the panel under the list. False when the view can't show it,
  /// as it isn't listing that episode of a podcast.
  bool showDetails(String path) => _showDetails?.call(path) ?? false;
}

/// The part of the view that hears of what its [LibraryViewController] is
/// asked.
extension LibraryViewControllerAttach on LibraryViewController {
  // ignore: use_setters_to_change_properties
  void attach(
    void Function(int id)? rename, [
    bool Function(String path)? showDetails,
  ]) {
    _rename = rename;
    _showDetails = showDetails;
  }
}
