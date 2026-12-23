part of "rip_bloc.dart";

/// Where the ripping of a disc is.
@MappableEnum()
enum RipPhase {
  /// Waiting for a folder and a start.
  idle,
  ripping,

  /// Every track that could be read is saved.
  done,

  /// The user stopped it.
  stopped,

  /// The folder could not be written to.
  folderFailed,
}

/// The folder, the track being copied and how it went.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RipState with RipStateMappable {
  const RipState({
    this.phase = RipPhase.idle,
    this.folder,
    this.template,
    this.track = 0,
    this.total = 0,
    this.fraction = 0,
    this.step = RipStep.ripping,
    this.written = 0,
    this.failed = const [],
    this.outputFolder,
  });

  final RipPhase phase;

  /// The folder the user chose.
  final String? folder;

  /// The template typed for this rip, or null for the one it came with.
  final String? template;

  /// The track being copied, counted from 1.
  final int track;
  final int total;

  /// How much of that track is done, 0 to 1.
  final double fraction;

  /// What is being done to that track.
  final RipStep step;

  /// How many tracks were saved.
  final int written;

  /// The numbers of the tracks the disc could not give.
  final List<int> failed;

  /// The folder of the album the tracks were saved in.
  final String? outputFolder;

  /// How much of the whole disc is done, 0 to 1.
  double get overall => total == 0 ? 0 : ((track - 1) + fraction) / total;
}
