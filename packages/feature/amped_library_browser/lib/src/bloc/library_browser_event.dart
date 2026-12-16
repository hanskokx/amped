part of "library_browser_bloc.dart";

/// What changes how the Media Library was left.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class LibraryBrowserEvent with LibraryBrowserEventMappable {
  const LibraryBrowserEvent();
}

/// The saved settings are to be read, once.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class LibraryBrowserStarted extends LibraryBrowserEvent
    with LibraryBrowserStartedMappable {
  const LibraryBrowserStarted();
}

/// The library changed how it is left: remember [settings] now and save them.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class LibraryBrowserSettingsChanged extends LibraryBrowserEvent
    with LibraryBrowserSettingsChangedMappable {
  const LibraryBrowserSettingsChanged(this.settings);

  final LibraryViewSettings settings;
}

/// Preferences changed how the library sorts and filters: like
/// [LibraryBrowserSettingsChanged], and the library is to take them up.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class LibraryBrowserPreferencesChanged extends LibraryBrowserEvent
    with LibraryBrowserPreferencesChangedMappable {
  const LibraryBrowserPreferencesChanged(this.settings);

  final LibraryViewSettings settings;
}
