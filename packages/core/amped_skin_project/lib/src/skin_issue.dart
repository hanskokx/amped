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

  /// The skin has no name.
  missingName,

  /// A classic bitmap is too small for what the player draws from it.
  sheetTooSmall,

  /// A classic bitmap is smaller than usual, so some extras are missing.
  sheetIncomplete,

  /// A classic bitmap's size cannot be read.
  unreadableImage,

  /// A script does not compile.
  scriptError,

  /// The compiler warns about a script.
  scriptWarning,

  /// A script, or a file it includes, is newer than its `.maki`.
  scriptOutOfDate,

  /// The markup of an XML file is broken; one code for each [XmlFaultKind].
  xmlDeclarationNotFirst,
  xmlSecondRoot,
  xmlUnclosed,
  xmlUnopened,
  xmlUnterminated,
}

/// A problem found in a skin project.
class SkinIssue {
  const SkinIssue(
    this.severity,
    this.code,
    this.path, {
    this.line,
    this.column,
    this.subject,
    this.found,
  });

  final SkinIssueSeverity severity;
  final SkinIssueCode code;

  /// The file the problem is in or about.
  final String path;

  /// The line (from 1) in [path], when the problem is in its text.
  final int? line;

  /// The column (from 1), for a problem the compiler found.
  final int? column;

  /// What the problem names: the file a reference is to, the size a bitmap
  /// should have, or what the compiler says.
  final String? subject;

  /// What there is in place of [subject]: the size a bitmap has.
  final String? found;

  @override
  String toString() =>
      "$severity $code $path${line == null ? "" : ":$line"}"
      "${subject == null ? "" : " ($subject)"}";
}
