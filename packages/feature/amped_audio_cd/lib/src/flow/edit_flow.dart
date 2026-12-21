import "package:flutter/widgets.dart";

import "../classes/audio_disc.dart";
import "../classes/disc_edits.dart";
import "../generated/audio_cd_localizations.dart";
import "../screens/disc_metadata_editor.dart";

/// The way into the window that edits a disc's metadata: the host decides what
/// the edits are kept as and what closing the window means.
class DiscEditFlow extends StatelessWidget {
  const DiscEditFlow({
    required this.disc,
    required this.onSave,
    required this.onClose,
    this.tracks,
    super.key,
  });

  final AudioDisc disc;

  /// The tracks to edit; null for the whole disc.
  final Set<int>? tracks;

  /// Keeps what was edited. The window is closed after.
  final void Function(DiscEdits edits) onSave;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [AudioCdLocalizations.delegate],
    child: DiscMetadataEditor(
      disc: disc,
      tracks: tracks,
      onSave: (edits) {
        onSave(edits);
        onClose();
      },
      onCancel: onClose,
    ),
  );
}
