import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_tags/amped_tags.dart";

/// Reads the tags of a file (a background read in the app; tests pass a
/// synchronous one).
typedef TagReader = Future<FileTags> Function(String path);

/// Saves the changed fields of a file and, when given, replaces its
/// embedded pictures.
typedef FileInfoSaver = Future<void> Function(
  String path,
  Map<TagField, String> changes, {
  List<EmbeddedPicture>? pictures,
  Id3Edit? id3,
});

/// Reads what a file says about its audiobook; null when it is not one.
typedef BookReader = Future<AudiobookInfo?> Function(String path);

/// Reads what is known about a video file; null when it has no picture.
typedef VideoReader = Future<VideoInfo?> Function(String path);

/// Reads the pictures embedded in a file.
typedef PictureReader = Future<FilePictures> Function(String path);

/// Lets the user pick an image file; its bytes, or `null` when cancelled.
typedef ImageOpener = Future<Uint8List?> Function();

/// Lets the user save a picture to an image file.
typedef ImageExporter = Future<void> Function(EmbeddedPicture picture);

/// Finds the cover of an album online.
typedef CoverDownloader = Future<Uint8List?> Function({
  required String artist,
  required String album,
});

/// What File Info asks of the world: the files, the web and the user's
/// pickers. Every call returns a `Result`, so the screen never catches an
/// exception.
class FileInfoApi {
  const FileInfoApi({
    required this._read,
    required this._readPictures,
    required this._readBook,
    required this._readVideo,
    required this._save,
    required this._openImage,
    required this._downloadImage,
    required this._downloadBookImage,
    required this._makeFileIcon,
    this._exportImage,
    this._storeImage,
  });

  final TagReader _read;
  final PictureReader _readPictures;
  final BookReader _readBook;
  final VideoReader _readVideo;
  final FileInfoSaver _save;
  final ImageOpener _openImage;
  final CoverDownloader _downloadImage;
  final CoverDownloader _downloadBookImage;
  final Future<Uint8List?> Function(Uint8List cover) _makeFileIcon;
  final ImageExporter? _exportImage;
  final Future<bool> Function(String path, Uint8List bytes)? _storeImage;

  /// Whether a picture can be saved to a file ("Save As...").
  bool get canExportImage => _exportImage != null;

  /// Whether a cover can be kept in the database, for a file that can't hold
  /// pictures.
  bool get canStoreImage => _storeImage != null;

  /// The tags of the file at [path].
  Future<Result<FileTags, AppError>> tags(String path) => Guard.run(
    () => _read(path),
    module: "FileInfoApi",
    method: "tags",
  );

  /// The audiobook the file at [path] is part of, or null when it is none.
  Future<Result<AudiobookInfo?, AppError>> book(String path) => Guard.run(
    () => _readBook(path),
    module: "FileInfoApi",
    method: "book",
  );

  /// What is known about the video at [path], or null when it is none.
  Future<Result<VideoInfo?, AppError>> video(String path) => Guard.run(
    () => _readVideo(path),
    module: "FileInfoApi",
    method: "video",
  );

  /// The pictures embedded in the file at [path].
  Future<Result<FilePictures, AppError>> pictures(String path) => Guard.run(
    () => _readPictures(path),
    module: "FileInfoApi",
    method: "pictures",
  );

  /// Writes the changes. The error's message is what the user is told.
  Future<Result<void, AppError>> save(
    String path,
    Map<TagField, String> changes, {
    List<EmbeddedPicture>? pictures,
    Id3Edit? id3,
  }) => Guard.run(
    () => _save(path, changes, pictures: pictures, id3: id3),
    map: (exception) => exception is TagWriteException
        ? UnexpectedError(exception.message, cause: exception)
        : null,
    module: "FileInfoApi",
    method: "save",
  );

  /// The image the user picks, or null when they cancel.
  Future<Result<Uint8List?, AppError>> pickImage() => Guard.run(
    _openImage,
    module: "FileInfoApi",
    method: "pickImage",
  );

  /// Saves [picture] to a file the user picks.
  Future<Result<void, AppError>> exportPicture(EmbeddedPicture picture) =>
      Guard.run(
        () async => _exportImage?.call(picture),
        module: "FileInfoApi",
        method: "exportPicture",
      );

  /// The cover of [album] by [artist] from the web, or null when none is
  /// found.
  Future<Result<Uint8List?, AppError>> downloadCover({
    required String artist,
    required String album,
  }) => Guard.run(
    () => _downloadImage(artist: artist, album: album),
    module: "FileInfoApi",
    method: "downloadCover",
  );

  /// The cover of the audiobook [book] by [author], or null when none is
  /// found.
  Future<Result<Uint8List?, AppError>> downloadBookCover({
    required String author,
    required String book,
  }) => Guard.run(
    () => _downloadBookImage(artist: author, album: book),
    module: "FileInfoApi",
    method: "downloadBookCover",
  );

  /// Keeps [bytes] as the cover of [path] in the database. Whether it was.
  Future<Result<bool, AppError>> storeCover(String path, Uint8List bytes) =>
      Guard.run(
        () async => await _storeImage?.call(path, bytes) ?? false,
        module: "FileInfoApi",
        method: "storeCover",
      );

  /// The 32x32 file icon made from [cover], or null when it can't be made.
  Future<Result<Uint8List?, AppError>> fileIcon(Uint8List cover) => Guard.run(
    () => _makeFileIcon(cover),
    module: "FileInfoApi",
    method: "fileIcon",
  );
}
