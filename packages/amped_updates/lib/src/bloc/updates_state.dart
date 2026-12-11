part of "updates_bloc.dart";

/// What Amped does about new releases.
@MappableEnum()
enum UpdateMode {
  /// Downloads a new release and opens its installer.
  automatic,

  /// Says there is one, and leaves the rest to the user.
  notify,

  /// Doesn't look for any.
  off;

  static UpdateMode fromName(String? name) =>
      values.asNameMap()[name] ?? notify;
}

/// How far the download of the announced release is.
@MappableEnum()
enum UpdateDownload { none, running, done, failed }

/// The mode, the newest release found and how far its download is.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class UpdatesState with UpdatesStateMappable {
  const UpdatesState({
    this.mode = UpdateMode.notify,
    this.target,
    this.release,
    this.download = UpdateDownload.none,
    this.progress = 0,
    this.file,
  });

  final UpdateMode mode;

  /// How Amped was installed; null when it can't update this install.
  final InstallTarget? target;

  /// The newest release found.
  final UpdateInfo? release;

  final UpdateDownload download;

  /// How much of the running download has arrived, from 0 to 1.
  final double progress;

  /// The downloaded file, once [download] is done.
  final File? file;

  /// The file of [release] that updates this install, if it has one.
  UpdateAsset? get asset {
    final release = this.release;
    return release == null ? null : target?.assetFor(release);
  }
}
