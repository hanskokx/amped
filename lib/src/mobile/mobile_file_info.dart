import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";

import "../dialogs/file_info_page.dart";
import "../player/playlist.dart";
import "../tags/tag_io.dart";
import "../tags/tag_lookup.dart";
import "device_music.dart";
import "mobile_shell.dart";

/// The desktop's File Info dialog as a page, for a file on the device. It
/// pops with true after OK, and with false or null when cancelled.
class MobileFileInfoPage extends StatelessWidget {
  const MobileFileInfoPage({
    required this.shell,
    required this.path,
    this.read = readFileTagsInBackground,
    this.readPictures = readFilePicturesInBackground,
    super.key,
  });

  final MobileShell shell;
  final String path;
  final TagReader read;
  final PictureReader readPictures;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return Scaffold(
      appBar: AppBar(title: Text(text.fileInfoTitle)),
      body: SafeArea(
        top: false,
        child: FileInfoPage(
          path: path,
          read: read,
          readPictures: readPictures,
          save: _save,
          openImage: _openImage,
          // The phone has no "Save As" picker.
          exportImage: null,
          onClose: ({required ok}) => Navigator.of(context).pop(ok),
          lookup: lookUpTags,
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
    await writeFileTagsInBackground(
      path,
      changes,
      pictures: pictures,
      id3: id3,
    );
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
/// track of the Music library or a server): there are no tags to edit.
class MobileTrackDetails extends StatelessWidget {
  const MobileTrackDetails({
    required this.entry,
    required this.localizations,
    super.key,
  });

  final PlaylistEntry entry;
  final AppLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    final text = localizations;
    final length = entry.duration;
    final title = entry.trackTitle ?? entry.playingTitle;
    final rows = [
      // A stream with no name is titled by its address, shown below.
      (text.tagTitle, title == entry.location ? null : title),
      (text.tagArtist, entry.artist),
      (text.tagAlbum, entry.album),
      (text.mlColumnLength, length == null ? null : _clock(length)),
      // A source's own address says nothing to a person.
      (text.fileInfoAddress, entry.isSource ? null : entry.location),
    ];
    return AlertDialog(
      title: Text(text.fileInfoTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, value) in rows)
              if (value != null && value.isNotEmpty) ...[
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectableText(value),
                ),
              ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text.close),
        ),
      ],
    );
  }

  static String _clock(Duration length) {
    final seconds = (length.inSeconds % 60).toString().padLeft(2, "0");
    return "${length.inMinutes}:$seconds";
  }
}
