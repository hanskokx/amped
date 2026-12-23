import "package:amped_l10n/amped_l10n.dart";
import "package:amped_tags/amped_tags.dart";

/// What a failure with a file's tags says, in the words of the user's language.
extension TagFailureText on TagFailure {
  /// The system's own words, or the app's wording of what it found.
  String describe(AppLocalizations l10n) {
    final text = this.text;
    if (text != null) return text;
    return switch (problem!) {
      TagProblem.unsupportedFileType => l10n.tagProblemUnsupportedFileType,
      TagProblem.unsupportedOggCodec => l10n.tagProblemUnsupportedOggCodec,
      TagProblem.unusualOggLayout => l10n.tagProblemUnusualOggLayout,
      TagProblem.multiplexedOgg => l10n.tagProblemMultiplexedOgg,
      TagProblem.oggBlockTooLarge => l10n.tagProblemOggBlockTooLarge,
      TagProblem.flacCommentsTooLarge => l10n.tagProblemFlacCommentsTooLarge,
      TagProblem.flacPictureTooLarge => l10n.tagProblemFlacPictureTooLarge,
      TagProblem.unsupportedPictureType =>
        l10n.tagProblemUnsupportedPictureType,
      TagProblem.unsafeMp4Layout => l10n.tagProblemUnsafeMp4Layout,
    };
  }
}
