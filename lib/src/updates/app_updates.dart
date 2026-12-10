import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:amped_update_checker/amped_update_checker.dart";
import "package:flutter/foundation.dart";
import "package:path_provider/path_provider.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:url_launcher/url_launcher.dart";

/// What Amped does about new releases.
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
enum UpdateDownload { none, running, done, failed }

/// New releases: finding them, as [mode] allows, and downloading and opening
/// the one that suits how Amped was installed.
class AppUpdates extends ChangeNotifier {
  AppUpdates({
    required this.checker,
    required this.announce,
    UpdateDownloader? downloader,
    Future<InstallTarget?> Function()? detect,
    Future<Directory> Function()? downloads,
    Future<bool> Function(Uri url)? launch,
  }) : _downloader = downloader ?? UpdateDownloader(source: releaseFiles),
       _detect = detect ?? InstallTarget.detect,
       _downloads = downloads ?? _downloadsFolder,
       _launch = launch ?? launchUrl;

  /// Where people get Amped by hand.
  static final Uri website = Uri.parse("https://www.amped-player.com/");

  /// Where every file Amped downloads has to come from.
  static const releaseFiles =
      "https://github.com/hanskokx/amped/releases/download/";

  static const _modeKey = "amped.update_mode";

  /// The release whose installer automatic updating last opened.
  static const _openedKey = "amped.update_opened";

  final UpdateChecker checker;

  /// Shows the user a release.
  final ValueChanged<UpdateInfo> announce;

  final UpdateDownloader _downloader;
  final Future<InstallTarget?> Function() _detect;
  final Future<Directory> Function() _downloads;
  final Future<bool> Function(Uri url) _launch;

  StreamSubscription<UpdateInfo>? _found;
  bool _disposed = false;

  UpdateMode get mode => _mode;
  UpdateMode _mode = UpdateMode.notify;

  /// How Amped was installed; null when it can't update this install.
  InstallTarget? get target => _target;
  InstallTarget? _target;

  /// The newest release found.
  UpdateInfo? get release => _release;
  UpdateInfo? _release;

  /// The file of [release] that updates this install, if it has one.
  UpdateAsset? get asset {
    final release = _release;
    return release == null ? null : _target?.assetFor(release);
  }

  UpdateDownload get download => _download;
  UpdateDownload _download = UpdateDownload.none;

  /// How much of the running download has arrived, from 0 to 1.
  double get progress => _progress;
  double _progress = 0;

  /// The downloaded file, once [download] is done.
  File? get file => _file;
  File? _file;

  /// Reads the saved mode and, unless it is off, starts looking.
  Future<void> start() async {
    final prefs = await SharedPreferences.getInstance();
    _mode = UpdateMode.fromName(prefs.getString(_modeKey));
    _target = await _detect();
    if (_disposed) return;
    notifyListeners();
    _found = checker.updates.listen((release) => unawaited(found(release)));
    if (_mode != UpdateMode.off) checker.start();
  }

  Future<void> setMode(UpdateMode mode) async {
    final before = _mode;
    if (mode == before) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modeKey, mode.name);
    if (mode == UpdateMode.off) {
      checker.stop();
    } else if (before == UpdateMode.off) {
      checker.start();
    }
    // A release already found is not found again.
    final release = _release;
    if (mode == UpdateMode.automatic &&
        release != null &&
        _download == UpdateDownload.none) {
      await found(release);
    }
  }

  /// A release newer than the running app: announces it, in automatic mode
  /// once it is downloaded, and then opens it too.
  @visibleForTesting
  Future<void> found(UpdateInfo release) async {
    if (_mode == UpdateMode.off) return;
    if (_release?.version != release.version) {
      _download = UpdateDownload.none;
      _file = null;
    }
    _release = release;
    notifyListeners();
    if (_mode != UpdateMode.automatic || asset == null) {
      announce(release);
      return;
    }
    await fetch();
    if (_disposed || !identical(_release, release)) return;
    announce(release);
    if (_download != UpdateDownload.done || _mode != UpdateMode.automatic) {
      return;
    }
    // Once for each release: it is announced again on every start until it
    // is installed.
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_openedKey) == release.version) return;
    await prefs.setString(_openedKey, release.version);
    await openDownload();
  }

  /// Downloads [asset] to the Downloads folder.
  Future<void> fetch() async {
    final asset = this.asset;
    final release = _release;
    if (asset == null || _download == UpdateDownload.running) return;
    _download = UpdateDownload.running;
    _progress = 0;
    notifyListeners();
    File? file;
    try {
      file = await _downloader.download(
        asset,
        await _downloads(),
        onProgress: (progress) {
          // Whole percents are all that show.
          if (_disposed ||
              _release?.version != release?.version ||
              (progress * 100).floor() == _percent) {
            return;
          }
          _progress = progress;
          notifyListeners();
        },
      );
      if (_target?.kind == InstallKind.appImage) {
        // It is the app itself, and runs only when it is executable.
        await Process.run("chmod", ["+x", file.path]);
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not download the update",
        level: Level.warning,
        module: "AppUpdates",
        metadata: {"location": "${asset.url}", "error": "$error"},
      );
    }
    // A newer release has taken this one's place.
    if (_disposed || _release?.version != release?.version) return;
    _file = file;
    _download = file == null ? UpdateDownload.failed : UpdateDownload.done;
    notifyListeners();
  }

  int get _percent => (_progress * 100).floor();

  /// Opens the downloaded installer; the folder it is in for an AppImage,
  /// which would only hand over to the running Amped, and when nothing opens
  /// the file.
  Future<void> openDownload() async {
    final file = _file;
    if (file == null) return;
    if (_target?.kind != InstallKind.appImage &&
        await _tryLaunch(Uri.file(file.path))) {
      return;
    }
    await _tryLaunch(Uri.directory(file.parent.path));
  }

  Future<bool> _tryLaunch(Uri url) async {
    try {
      return await _launch(url);
    } on Object catch (error) {
      Arcane.log(
        "Could not open the update",
        level: Level.warning,
        module: "AppUpdates",
        metadata: {"location": "$url", "error": "$error"},
      );
      return false;
    }
  }

  void openWebsite() => unawaited(_tryLaunch(website));

  static Future<Directory> _downloadsFolder() async {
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

  @override
  void dispose() {
    _disposed = true;
    unawaited(_found?.cancel());
    checker.dispose();
    super.dispose();
  }
}
