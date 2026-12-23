part of "file_info_bloc.dart";

/// What happens in the File Info dialog that is more than typing in a field.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class FileInfoEvent with FileInfoEventMappable {
  const FileInfoEvent();
}

/// The dialog opened: read the file's tags and pictures.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoStarted extends FileInfoEvent with FileInfoStartedMappable {
  const FileInfoStarted();
}

/// Load Artwork... ([replaceSelected] false: a new picture of the chosen
/// type) or Change... ([replaceSelected] true: new image data for the
/// selected picture).
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureLoadRequested extends FileInfoEvent
    with FileInfoPictureLoadRequestedMappable {
  const FileInfoPictureLoadRequested({required this.replaceSelected});

  final bool replaceSelected;
}

/// Download Artwork: the album's cover from the web, as a new picture.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureDownloadRequested extends FileInfoEvent
    with FileInfoPictureDownloadRequestedMappable {
  const FileInfoPictureDownloadRequested({
    required this.artist,
    required this.album,
    this.audiobook = false,
  });

  final String artist;
  final String album;

  /// Whether [artist] and [album] are an audiobook's author and name.
  final bool audiobook;
}

/// Picks one of the pictures in the list.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureSelected extends FileInfoEvent
    with FileInfoPictureSelectedMappable {
  const FileInfoPictureSelected(this.index);

  final int index;
}

/// Changes the type the next loaded picture gets.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureTypeChanged extends FileInfoEvent
    with FileInfoPictureTypeChangedMappable {
  const FileInfoPictureTypeChanged(this.type);

  final ArtworkType type;
}

/// Removes the selected picture.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureDeleted extends FileInfoEvent
    with FileInfoPictureDeletedMappable {
  const FileInfoPictureDeleted();
}

/// Save As...: writes the selected picture to a file.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoPictureExported extends FileInfoEvent
    with FileInfoPictureExportedMappable {
  const FileInfoPictureExported();
}

/// A lookup's tags were put into the fields.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoLookupApplied extends FileInfoEvent
    with FileInfoLookupAppliedMappable {
  const FileInfoLookupApplied();
}

/// OK: writes the changed [changes], the [id3] edit and, when they were
/// edited, the pictures.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class FileInfoSaveRequested extends FileInfoEvent
    with FileInfoSaveRequestedMappable {
  const FileInfoSaveRequested({required this.changes, this.id3});

  final Map<TagField, String> changes;
  final Id3Edit? id3;
}
