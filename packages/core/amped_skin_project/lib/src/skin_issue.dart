/// How much a [SkinIssue] matters.
enum SkinIssueSeverity {
  /// The skin will not load or work as it is.
  error,

  /// The skin loads, but something is missing or ignored.
  warning,
}

/// What is wrong, without words: the studio words each one in the user's
/// language.
enum SkinIssueCode {
  /// A modern skin has no `skin.xml`.
  noSkinXml,

  /// An XML file names a file the skin does not have.
  missingReference,

  /// A script's source (`.m`) has no compiled `.maki` beside it.
  scriptNotCompiled,

  /// A classic skin has a bitmap the player has no use for.
  unrecognizedFile,

  /// A classic skin with no file at all.
  emptySkin,
}

/// A problem found in a skin project.
class SkinIssue {
  const SkinIssue(
    this.severity,
    this.code,
    this.path, {
    this.line,
    this.subject,
  });

  final SkinIssueSeverity severity;
  final SkinIssueCode code;

  /// The file the problem is in or about.
  final String path;

  /// The line (from 1) in [path], when the problem is in its text.
  final int? line;

  /// What the problem names: the file a reference is to.
  final String? subject;

  @override
  String toString() =>
      "$severity $code $path${line == null ? "" : ":$line"}"
      "${subject == null ? "" : " ($subject)"}";
}
