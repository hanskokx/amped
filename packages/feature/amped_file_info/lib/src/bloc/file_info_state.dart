part of "file_info_bloc.dart";

/// What the File Info dialog shows besides the text in its fields.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoState with FileInfoStateMappable {
  const FileInfoState({
    this.tags,
    this.book,
    this.video,
    this.filePictures,
    this.pictures = const [],
    this.picturesChanged = false,
    this.selectedPicture,
    this.newPictureType = ArtworkType.frontCover,
    this.notAnImage = false,
    this.downloading = false,
    this.noDownload = false,
    this.storedInDatabase = false,
    this.saving = false,
    this.saveError,
    this.lookupApplied = false,
    this.saved = false,
  });

  /// What the file holds, once read.
  final FileTags? tags;

  /// The audiobook the file is part of, read along with [tags]; null for
  /// any other file.
  final AudiobookInfo? book;

  /// The video the file is, read along with [tags]; null for any other
  /// file.
  final VideoInfo? video;

  /// The pictures the file holds, once read.
  final FilePictures? filePictures;

  /// The pictures as edited.
  final List<EmbeddedPicture> pictures;
  final bool picturesChanged;
  final int? selectedPicture;

  /// The type a loaded picture gets.
  final ArtworkType newPictureType;

  /// Whether the last picked file wasn't an image.
  final bool notAnImage;

  /// Whether a cover is being downloaded, or none was found.
  final bool downloading;
  final bool noDownload;

  /// Whether the downloaded cover went to the database.
  final bool storedInDatabase;

  final bool saving;
  final TagFailure? saveError;

  /// Whether a lookup's tags were put into the fields.
  final bool lookupApplied;

  /// Whether OK wrote the changes: the dialog closes.
  final bool saved;

  /// Whether the front cover is among the pictures.
  bool get hasFrontCover =>
      pictures.any((picture) => picture.type == ArtworkType.frontCover);

  /// Whether the file can take pictures (yes, until it says it can't).
  bool get canEditPictures => filePictures?.editable ?? true;
}
