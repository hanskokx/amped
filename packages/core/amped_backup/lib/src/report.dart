/// How a staged restore ended.
enum RestoreOutcome {
  applied,

  /// It failed, and the setup is as it was.
  rolledBack,

  /// It failed, and not all of the setup could be put back.
  failed,
}

/// A folder that files a restore brought back are missing from.
typedef MissingFolder = ({String folder, int count});

/// What there is to tell the user after a restore.
typedef RestoreReport = ({
  RestoreOutcome outcome,
  List<MissingFolder> missing,
  List<String> videoFolders,

  /// Where the copy of the setup from before is, when [outcome] is
  /// [RestoreOutcome.failed].
  String safetyFolder,
});
