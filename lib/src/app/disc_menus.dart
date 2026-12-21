import "dart:async";
import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_disc/amped_disc.dart";
import "package:window_dock/window_dock.dart";

import "amped_shell.dart";

/// The context menus of audio CDs in the Media Library: of the disc itself, and
/// of some of its tracks.
abstract final class DiscMenus {
  /// What to play for [path], which the system handed to the app as the disc
  /// that was put in: as [tracksAt], after a look at the drives ([monitor]),
  /// since the disc may have been put in a moment ago. A file is no disc, and
  /// is not worth that look.
  static Future<List<String>?> openedTracks(
    String path, {
    required AudioCdService? audioCd,
    required DiscMonitor? monitor,
  }) async {
    if (FileSystemEntity.typeSync(path) == FileSystemEntityType.file) {
      return null;
    }
    await monitor?.refresh();
    return tracksAt(path, audioCd: audioCd);
  }

  /// What to play for [path], the disc the system handed to the app: every
  /// track of the audio CD in the drives that [path] names, or null when it
  /// names none.
  static List<String>? tracksAt(
    String path, {
    required AudioCdService? audioCd,
  }) {
    final disc = audioCd?.discs.where((d) => d.disc.isAt(path)).firstOrNull;
    return disc == null
        ? null
        : [for (final track in audioCd!.tracksOf(disc)) track.path];
  }

  /// The menu of [disc]: rip it, look it up again, edit what is known of it,
  /// and drop what was edited.
  static List<NativeMenuItem> disc(AmpedShell shell, AudioDisc disc) {
    final text = shell.audioCdText;
    final service = shell.audioCd;
    return [
      NativeMenuItem(
        label: text.discMenuRip,
        onSelected: () => shell.ripDisc(disc),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.discMenuFetch,
        onSelected: () => unawaited(service?.fetchMetadata(disc)),
      ),
      NativeMenuItem(
        label: text.discMenuEdit,
        onSelected: () => shell.editDisc(disc),
      ),
      if (service?.isEdited(disc) ?? false)
        NativeMenuItem(
          label: text.discMenuReset,
          onSelected: () => unawaited(service?.resetEdits(disc)),
        ),
    ];
  }

  /// The menu of the tracks [selection] names: rip them, edit their names.
  static List<NativeMenuItem> tracks(
    AmpedShell shell,
    ({AudioDisc disc, Set<int> tracks}) selection,
  ) {
    final text = shell.audioCdText;
    final count = selection.tracks.length;
    return [
      NativeMenuItem(
        label: text.trackMenuRip(count),
        onSelected: () =>
            shell.ripDisc(selection.disc.limitedTo(selection.tracks)),
      ),
      NativeMenuItem(
        label: text.trackMenuEdit(count),
        onSelected: () =>
            shell.editDisc(selection.disc, tracks: selection.tracks),
      ),
    ];
  }
}
