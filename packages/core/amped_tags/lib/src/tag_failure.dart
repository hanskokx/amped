/// What the app itself knows about why a file's tags could not be read or
/// written, which a screen words in the user's language.
enum TagProblem {
  /// The file is not a kind the tag editor opens.
  unsupportedFileType,

  /// The Ogg file holds a codec that is not Vorbis, Opus, Speex or FLAC.
  unsupportedOggCodec,

  /// The Ogg file's first pages are laid out in a way the writer cannot
  /// rewrite.
  unusualOggLayout,

  /// The Ogg file holds more than one stream.
  multiplexedOgg,

  /// A block would be too large for Ogg FLAC.
  oggBlockTooLarge,

  /// The comments would be too large for FLAC.
  flacCommentsTooLarge,

  /// The picture would be too large for FLAC.
  flacPictureTooLarge,

  /// The image is of a type the file cannot hold.
  unsupportedPictureType,

  /// The MP4 is damaged, or laid out in a way the writer cannot rewrite.
  unsafeMp4Layout,
}

/// Why something with a file's tags failed: the words of the system, kept as
/// they were, or a [TagProblem] a screen puts into the user's language.
class TagFailure {
  const TagFailure.text(String this.text) : problem = null;

  const TagFailure.problem(TagProblem this.problem) : text = null;

  /// What the system said.
  final String? text;

  /// What the app found out.
  final TagProblem? problem;

  /// The failure in English, for the log and where there is no screen.
  String get english => text ?? _english(problem!);

  @override
  bool operator ==(Object other) =>
      other is TagFailure && other.text == text && other.problem == problem;

  @override
  int get hashCode => Object.hash(text, problem);

  @override
  String toString() => english;
}

String _english(TagProblem problem) => switch (problem) {
  TagProblem.unsupportedFileType => "Unsupported file type",
  TagProblem.unsupportedOggCodec => "Unsupported Ogg codec",
  TagProblem.unusualOggLayout => "Unusual Ogg header layout",
  TagProblem.multiplexedOgg => "Multiplexed Ogg streams aren't supported",
  TagProblem.oggBlockTooLarge => "Block too large for Ogg FLAC",
  TagProblem.flacCommentsTooLarge => "Comments too large for FLAC",
  TagProblem.flacPictureTooLarge => "Picture too large for FLAC",
  TagProblem.unsupportedPictureType =>
    "The file can't hold this image type. Use a JPEG or PNG image",
  TagProblem.unsafeMp4Layout =>
    "This MP4 file can't be rewritten safely, so it was left unchanged",
};
