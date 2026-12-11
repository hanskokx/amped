part of "updates_bloc.dart";

/// What happens to the updates: the app starts, a release is found, the
/// user chooses.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class UpdatesEvent with UpdatesEventMappable {
  const UpdatesEvent();
}

/// The app started: read the saved mode and, unless it is off, look for a
/// release.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesStarted extends UpdatesEvent with UpdatesStartedMappable {
  const UpdatesStarted();
}

/// Preferences chose what to do about new releases.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesModeChanged extends UpdatesEvent with UpdatesModeChangedMappable {
  const UpdatesModeChanged(this.mode);

  final UpdateMode mode;
}

/// A release newer than the running app was found.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesReleaseFound extends UpdatesEvent
    with UpdatesReleaseFoundMappable {
  const UpdatesReleaseFound(this.release);

  final UpdateInfo release;
}

/// Download the installer of the announced release.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesFetchRequested extends UpdatesEvent
    with UpdatesFetchRequestedMappable {
  const UpdatesFetchRequested();
}

/// Open the downloaded installer.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesOpenRequested extends UpdatesEvent
    with UpdatesOpenRequestedMappable {
  const UpdatesOpenRequested();
}

/// "Download and install": download the installer, then open it.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesInstallRequested extends UpdatesEvent
    with UpdatesInstallRequestedMappable {
  const UpdatesInstallRequested();
}

/// Open the website, where people get Amped by hand.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesWebsiteRequested extends UpdatesEvent
    with UpdatesWebsiteRequestedMappable {
  const UpdatesWebsiteRequested();
}
