import "dart:async";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:window_dock/window_dock.dart";

import "amped_shell.dart";

/// The context menus of audio CDs in the Media Library: of the disc itself, and
/// of some of its tracks.
abstract final class DiscMenus {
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
