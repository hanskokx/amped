/// How a staged restore ended.
enum RestoreOutcome { applied, rolledBack }

/// A folder that files a restore brought back are missing from.
typedef MissingFolder = ({String folder, int count});

/// What there is to tell the user after a restore.
typedef RestoreReport = ({
  RestoreOutcome outcome,
  List<MissingFolder> missing,
  List<String> videoFolders,
});
