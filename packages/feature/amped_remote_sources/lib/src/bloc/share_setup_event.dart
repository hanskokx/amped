part of "share_setup_bloc.dart";

/// What the user does in the setup of a share.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class ShareSetupEvent with ShareSetupEventMappable {
  const ShareSetupEvent();
}

/// A field changed: [form] is the whole form as it is now.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShareSetupChanged extends ShareSetupEvent with ShareSetupChangedMappable {
  const ShareSetupChanged(this.form);

  final ShareForm form;

  /// Leaves the form to say what of itself may be logged.
  @override
  String toString() => "ShareSetupChanged($form)";
}

/// The user asked to test this step and go to the next.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShareSetupNext extends ShareSetupEvent with ShareSetupNextMappable {
  const ShareSetupNext();
}

/// The user went back a step.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShareSetupBack extends ShareSetupEvent with ShareSetupBackMappable {
  const ShareSetupBack();
}

/// The user opened the folder at [path] while browsing.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShareSetupFolderOpened extends ShareSetupEvent
    with ShareSetupFolderOpenedMappable {
  const ShareSetupFolderOpened(this.path);

  final List<String> path;
}

/// The user saved the source.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShareSetupSaved extends ShareSetupEvent with ShareSetupSavedMappable {
  const ShareSetupSaved(this.settings);

  final SourceSettings settings;
}
