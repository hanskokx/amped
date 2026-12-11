/// A place the app can take the user to, whichever platform it runs on.
///
/// A feature never reaches into another feature's screens: it asks the
/// [AppNavigator] to open a destination, and the app layer decides how that
/// looks (a native window on a desktop, a page on a phone).
enum AppDestination {
  /// The preferences, on the page they were last on.
  preferences,

  /// The about page, with the version and the bug report.
  about,

  /// The skins: the installed ones, to pick from and add to.
  skins,

  /// The media sources: music on the device and the servers.
  mediaSources,
}

/// How the app moves between flows. The app layer implements it for each
/// platform; features and core packages depend on this interface only.
abstract interface class AppNavigator {
  /// Opens [destination], or brings it forward when it is open already.
  void open(AppDestination destination);

  /// Closes [destination]. Does nothing when it is not open.
  void close(AppDestination destination);

  /// Whether [destination] is open.
  bool isOpen(AppDestination destination);
}
