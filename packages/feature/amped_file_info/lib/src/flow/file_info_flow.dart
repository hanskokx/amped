import "dart:typed_data";

import "package:amped_tags/amped_tags.dart";
import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/file_info_api.dart";
import "../bloc/file_info_bloc.dart";
import "../generated/file_info_localizations.dart";
import "../screens/file_info_screen.dart";
import "../widgets/file_icon.dart";

/// The File Info dialog, the one way into this package. The host (a desktop
/// dialog window, a phone's page) supplies what only it can do: saving
/// (and refreshing whatever shows the file), picking and exporting images,
/// and keeping a cover in the database. Everything else, such as reading
/// the file and looking its tags up, File Info does itself, and the
/// arguments for those are there for tests.
class FileInfoFlow extends StatelessWidget {
  const FileInfoFlow({
    required this.path,
    required this.save,
    required this.openImage,
    required this.onClose,
    this.canEdit = true,
    this.exportImage,
    this.storeImage,
    this.lookup,
    this.source,
    this.read = readFileTagsInBackground,
    this.readPictures = readFilePicturesInBackground,
    this.downloadImage = _fetchArt,
    this.downloadBookImage = _fetchBookArt,
    this.audiobookFolder = false,
    this.readBook,
    this.video = false,
    this.readVideo,
    this.makeFileIcon = scaleToFileIcon,
    super.key,
  });

  /// The file to show.
  final String path;

  /// Whether this file's metadata and embedded artwork can be edited.
  final bool canEdit;

  /// Writes the changes the user made.
  final FileInfoSaver save;

  /// Lets the user pick an image file.
  final ImageOpener openImage;

  /// Called after OK (once saved) or Cancel, with whether it was OK.
  final void Function({required bool ok}) onClose;

  /// Saves a picture to a file; no "Save As..." button without one.
  final ImageExporter? exportImage;

  /// Keeps a cover in the database for a file that can't hold pictures;
  /// without it, Download needs a file that can.
  final Future<bool> Function(String path, Uint8List bytes)? storeImage;

  /// Looks up tags online; no "Look up tags..." button without one.
  final TagLookupFn? lookup;

  /// Where the file comes from, shown above its path.
  final String? source;

  /// Reads the tags and the pictures of a file.
  final TagReader read;
  final PictureReader readPictures;

  /// Finds the cover of an album online (the "Download Artwork" button).
  final CoverDownloader downloadImage;

  /// Finds the cover of an audiobook online, by author and book.
  final CoverDownloader downloadBookImage;

  /// Whether the file is in a folder of audiobooks, which makes it one.
  final bool audiobookFolder;

  /// Reads the file's audiobook; [readAudiobook] in the background without
  /// one.
  final BookReader? readBook;

  /// Whether the file's type is a video's.
  final bool video;

  /// Reads a [video] file's details, in the background without one.
  final VideoReader? readVideo;

  /// Makes the 32x32 PNG file icon from a front cover's image, or null
  /// when it can't.
  final Future<Uint8List?> Function(Uint8List cover) makeFileIcon;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [FileInfoLocalizations.delegate],
    child: Builder(
      builder: (context) => BlocProvider(
        create: (_) => FileInfoBloc(
          path: path,
          api: FileInfoApi(
            read: read,
            readPictures: readPictures,
            readBook:
                readBook ??
                (path) => readAudiobookInBackground(
                  path,
                  inAudiobookFolder: audiobookFolder,
                ),
            readVideo: !video
                ? (_) async => null
                : readVideo ?? readVideoInBackground,
            save: save,
            openImage: openImage,
            downloadImage: downloadImage,
            downloadBookImage: downloadBookImage,
            makeFileIcon: makeFileIcon,
            exportImage: exportImage,
            storeImage: storeImage,
          ),
        )..add(const FileInfoStarted()),
        child: FileInfoScreen(
          path: path,
          lookup: lookup,
          source: source,
          canEdit: canEdit,
          onClose: onClose,
        ),
      ),
    ),
  );
}

Future<Uint8List?> _fetchArt({
  required String artist,
  required String album,
}) => fetchAlbumArt(artist: artist, album: album);

Future<Uint8List?> _fetchBookArt({
  required String artist,
  required String album,
}) => fetchAlbumArt(artist: artist, album: album, audiobook: true);
