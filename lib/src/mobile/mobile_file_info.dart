import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:amped_file_info/amped_file_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart" show FolderKind, MediaFiles;
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_tags/amped_tags.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";

import "../common/item_info.dart";
import "device_music.dart";
import "mobile_shell.dart";

/// The desktop's File Info dialog as a page, for a file on the device. It
/// pops with true after OK, and with false or null when cancelled.
class MobileFileInfoPage extends StatelessWidget {
  const MobileFileInfoPage({
    required this.shell,
    required this.path,
    this.position = 1,
    this.total = 1,
    this.read = readFileTagsInBackground,
    this.readPictures = readFilePicturesInBackground,
    this.readBook,
    this.readVideo,
    super.key,
  });

  final MobileShell shell;
  final String path;

  /// This file's place among the [total] being looked at, from 1.
  final int position;
  final int total;
  final TagReader read;
  final PictureReader readPictures;
  final BookReader? readBook;
  final VideoReader? readVideo;

  /// Whether [path] is in a folder added as audiobooks (Android only).
  bool get _inAudiobookFolder {
    final music = shell.music;
    return music is FolderMusic &&
        music.watched.kindOf(path) == FolderKind.audiobooks;
  }

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return PlatformScaffold(
      appBar: PlatformAppBar(
        title: Text(
          total > 1
              ? text.mobileFileInfoProgress(position, total)
              : text.fileInfoTitle,
        ),
      ),
      body: SafeArea(
        top: false,
        child: FileInfoFlow(
          path: path,
          canEdit: !Platform.isIOS,
          read: read,
          readPictures: readPictures,
          readBook: readBook,
          video: MediaFiles.isVideo(path),
          readVideo: readVideo,
          audiobookFolder: _inAudiobookFolder,
          save: _save,
          openImage: _openImage,
          // The phone has no "Save As" picker.
          exportImage: null,
          onClose: ({required ok}) => Navigator.of(context).pop(ok),
          lookup: lookUpTags,
          source: ItemInfo.sourceLabel(path, text, shell.sources),
        ),
      ),
    );
  }

  /// Writes the changes, then re-reads the file wherever it is shown.
  Future<void> _save(
    String path,
    Map<TagField, String> changes, {
    List<EmbeddedPicture>? pictures,
    Id3Edit? id3,
  }) async {
    final staged = Platform.isAndroid
        ? await shell.bridge.prepareTagWrite(path)
        : null;
    try {
      await writeFileTagsInBackground(
        staged?.path ?? path,
        changes,
        pictures: pictures,
        id3: id3,
      );
      if (staged?.needsCommit ?? false) {
        await shell.bridge.commitTagWrite(path, staged!.path);
      }
    } finally {
      if (staged?.needsCommit ?? false) {
        await shell.bridge.cancelTagWrite(staged!.path);
      }
    }
    await shell.player.playlist.fileTagsChanged(path);
    if (shell.music case final FolderMusic folders) {
      await folders.library.refresh([path]);
      for (final folder in folders.folders) {
        await folders.libraryOf(folder).refresh([path]);
      }
    }
    if (pictures != null) shell.albumArt.refresh();
  }

  Future<Uint8List?> _openImage() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: "image",
          mimeTypes: ["image/*"],
          uniformTypeIdentifiers: ["public.image"],
        ),
      ],
    );
    if (file == null) return null;
    try {
      return await File(file.path).readAsBytes();
    } on Object catch (error) {
      Arcane.log(
        "Could not read the picked image",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileFileInfo",
      );
      shell.showMessage(shell.localizations.mobileImportFailed);
      return null;
    }
  }
}

/// What is known of an entry that is no file on the device (a stream, or a
/// track of the Music library or a server): there are no tags to edit. A page
/// that pops with true after Next or Close, and with null when left.
class MobileTrackDetails extends StatefulWidget {
  const MobileTrackDetails({
    required this.entry,
    required this.localizations,
    required this.readCover,
    this.info,
    this.position = 1,
    this.total = 1,
    super.key,
  });

  final PlaylistEntry entry;
  final AppLocalizations localizations;

  /// The cover of a location, or null when it has none.
  final Future<Uint8List?> Function(String location) readCover;
  final int position;
  final int total;

  /// Where the entry comes from, and the server's address.
  final ItemInfo? info;

  @override
  State<MobileTrackDetails> createState() => _MobileTrackDetailsState();
}

class _MobileTrackDetailsState extends State<MobileTrackDetails> {
  late final Future<Uint8List?> _cover = _loadCover();

  Future<Uint8List?> _loadCover() async {
    try {
      return await widget.readCover(widget.entry.location);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.localizations;
    final entry = widget.entry;
    final length = entry.duration;
    final title = entry.trackTitle ?? entry.playingTitle;
    // A source's own address says nothing to a person, and a picked file's
    // content address is not one a person can use.
    final address = entry.isSource || entry.location.startsWith("content://")
        ? null
        : entry.location;
    final rows = [
      // A stream with no name is titled by its address, shown below.
      (text.tagTitle, title == entry.location ? null : title),
      (text.tagArtist, entry.artist),
      (text.tagAlbum, entry.album),
      (text.mlColumnLength, length == null ? null : _clock(length)),
      (text.fileInfoSource, widget.info?.source),
      (text.itemInfoServer, widget.info?.server),
      (text.fileInfoAddress, address),
    ];
    final last = widget.position >= widget.total;
    return PlatformScaffold(
      appBar: PlatformAppBar(
        title: Text(
          widget.total > 1
              ? text.mobileFileInfoProgress(widget.position, widget.total)
              : text.fileInfoTitle,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<Uint8List?>(
              future: _cover,
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                if (bytes == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            for (final (label, value) in rows)
              if (value != null && value.isNotEmpty) ...[
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PlatformSelectableText(value),
                ),
              ],
            Align(
              alignment: Alignment.centerRight,
              child: PlatformFilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(last ? text.close : text.mobileFileInfoNext),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _clock(Duration length) {
    final seconds = (length.inSeconds % 60).toString().padLeft(2, "0");
    return "${length.inMinutes}:$seconds";
  }
}
