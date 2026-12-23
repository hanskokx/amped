part of "rip_bloc.dart";

/// What the user does in the rip window.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class RipEvent with RipEventMappable {
  const RipEvent();
}

/// The user picked the folder to rip to.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RipFolderChosen extends RipEvent with RipFolderChosenMappable {
  const RipFolderChosen(this.folder);

  final String folder;
}

/// The user changed how this rip's folders and files are named.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RipTemplateChanged extends RipEvent with RipTemplateChangedMappable {
  const RipTemplateChanged(this.template);

  final String template;
}

/// The user started ripping.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RipStarted extends RipEvent with RipStartedMappable {
  const RipStarted();
}

/// The user stopped ripping.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RipStopped extends RipEvent with RipStoppedMappable {
  const RipStopped();
}
