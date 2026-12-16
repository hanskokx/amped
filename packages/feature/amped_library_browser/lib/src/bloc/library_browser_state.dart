part of "library_browser_bloc.dart";

/// How the Media Library was left (source, picks, sorting, column order),
/// which a window opened later starts from.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class LibraryBrowserState with LibraryBrowserStateMappable {
  const LibraryBrowserState({
    this.settings = const LibraryViewSettings(),
    this.saved = false,
    this.read = false,
    this.preferencesRevision = 0,
  });

  final LibraryViewSettings settings;

  /// Whether settings were ever saved: when not, a view may start from
  /// settings of its own.
  final bool saved;

  /// Whether the saved settings have been read.
  final bool read;

  /// Counts the changes made in Preferences, for the library to take up.
  final int preferencesRevision;
}
