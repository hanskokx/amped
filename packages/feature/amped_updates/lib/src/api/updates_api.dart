import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:path_provider/path_provider.dart";
import "package:url_launcher/url_launcher.dart";

import "../install_target.dart";
import "../update_downloader.dart";
import "../update_info.dart";

/// What the updates feature asks of the machine: how Amped was installed,
/// the Downloads folder, the network and whatever opens a file or a page.
/// The calls that can fail return a `Result`.
class UpdatesApi {
  UpdatesApi({
    UpdateDownloader? downloader,
    Future<InstallTarget?> Function()? detect,
    Future<Directory> Function()? downloads,
    Future<bool> Function(Uri url)? launch,
    Future<bool> Function(File file)? install,
  }) : _downloader = downloader ?? UpdateDownloader(source: releaseFiles),
       _detect = detect ?? InstallTarget.detect,
       _downloads = downloads ?? _downloadsFolder,
       _launch = launch ?? launchUrl,
       _install = install;

  /// Where people get Amped by hand.
  static final Uri website = Uri.parse("https://www.amped-player.com/");

  /// Where every file Amped downloads has to come from.
  static const releaseFiles =
      "https://github.com/hanskokx/amped/releases/download/";

  final UpdateDownloader _downloader;
  final Future<InstallTarget?> Function() _detect;
  final Future<Directory> Function() _downloads;
  final Future<bool> Function(Uri url) _launch;

  /// Hands a package to the system's installer: Android's, which the app
  /// reaches through its runner.
  final Future<bool> Function(File file)? _install;

  /// Opens the system's installer for [file]. Whether it opened.
  Future<bool> install(File file) async {
    final result = await guard(() async => await _install?.call(file) ?? false);
    if (result.isFailure) {
      Arcane.log(
        "Could not open the installer",
        level: Level.warning,
        module: "UpdatesApi",
        metadata: {"location": file.path, "error": result.error.message},
      );
      return false;
    }
    return result.value;
  }

  /// How Amped was installed; null when it can't update this install.
  Future<InstallTarget?> detectTarget() => _detect();

  /// Downloads [asset] to the Downloads folder, and makes it executable when
  /// it is an AppImage ([kind]), which is the app itself.
  Future<Result<File, AppError>> download(
    UpdateAsset asset, {
    required InstallKind? kind,
    void Function(double progress)? onProgress,
  }) async {
    final result = await guard(() async {
      final file = await _downloader.download(
        asset,
        await _downloads(),
        onProgress: onProgress,
      );
      if (kind == InstallKind.appImage) {
        await Process.run("chmod", ["+x", file.path]);
      }
      return file;
    });
    if (result.isFailure) {
      Arcane.log(
        "Could not download the update",
        level: Level.warning,
        module: "UpdatesApi",
        metadata: {"location": "${asset.url}", "error": result.error.message},
      );
    }
    return result;
  }

  /// Opens [url] (a page, a file or a folder). Whether anything opened.
  Future<bool> open(Uri url) async {
    final result = await guard(() => _launch(url));
    if (result.isFailure) {
      Arcane.log(
        "Could not open the update",
        level: Level.warning,
        module: "UpdatesApi",
        metadata: {"location": "$url", "error": result.error.message},
      );
      return false;
    }
    return result.value;
  }

  static Future<Directory> _downloadsFolder() async {
    // Android lends the installer a file from the app's own cache.
    if (Platform.isAndroid) {
      return Directory("${(await getTemporaryDirectory()).path}/updates");
    }
    final folder = await getDownloadsDirectory();
    final home = Platform.environment["HOME"];
    // Linux gives the home folder, or nothing, when no Downloads folder is
    // set up, as can be the case inside a Flatpak.
    if (home != null && (folder == null || folder.path == home)) {
      return Directory("$home/Downloads");
    }
    if (folder == null) {
      throw const FileSystemException("There is no Downloads folder");
    }
    return folder;
  }
}
