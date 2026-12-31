import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "../cache/tag_cache.dart";
import "../classes/folder_kind.dart";
import "../files/folder_tags.dart";
import "media_library.dart";
import "watch_folders.dart";

/// The local files by the [FolderKind] of the folder they are in: the music,
/// the audiobooks, the podcasts, the movies, the TV shows and the plain
/// videos — of which nothing is said, or said to hold videos — each as a
/// library of its own. Books, episodes and movies are named from their
/// folders where their tags say nothing, and books and podcast episodes show
/// how much of them was played.
///
/// The files stay in [local] and [videos]; what is here follows them.
class LocalFolderViews extends ArcaneService {
  LocalFolderViews({
    required this.local,
    required this.folders,
    this.videos,
    this.progressStore,
  }) {
    local.addListener(_later);
    videos?.addListener(_later);
    folders.addListener(_update);
  }

  final MediaLibrary local;
  final MediaLibrary? videos;
  final WatchFolders folders;
  final ProgressStore? Function()? progressStore;

  /// Names a season that has no folder of its own.
  String Function(int season) seasonLabel = _season;
  static String _season(int season) => "Season $season";

  final MediaLibrary music = MediaLibrary();
  final MediaLibrary books = MediaLibrary();
  final MediaLibrary podcasts = MediaLibrary();
  final MediaLibrary movies = MediaLibrary.videos();
  final MediaLibrary shows = MediaLibrary.videos();
  final MediaLibrary otherVideos = MediaLibrary.videos();

  final Map<String, PlaybackProgress> _progress = {};
  Timer? _timer;
  bool _disposed = false;

  /// Whether some audio is not music, so the local library as a whole is
  /// not the local music.
  bool get hasSpoken => folders.folders.any((folder) {
    final kind = folders.kindFor(folder);
    return kind == FolderKind.audiobooks || kind == FolderKind.podcasts;
  });

  /// Whether how far [path] was played is worth keeping.
  bool keepsProgress(String path) => switch (folders.kindOf(path)) {
    FolderKind.audiobooks || FolderKind.podcasts => true,
    _ => false,
  };

  /// At most every 300 ms while a scan is still adding files, so a big
  /// folder is not sorted again after each batch.
  void _later() {
    if (_disposed) return;
    if (!local.scanning && !(videos?.scanning ?? false)) return _update();
    _timer ??= Timer(const Duration(milliseconds: 300), _update);
  }

  void _update() {
    _timer?.cancel();
    _timer = null;
    if (_disposed) return;
    final audio = <FolderKind, List<TrackTags>>{};
    for (final track in local.tracks) {
      (audio[folders.kindOf(track.path)] ??= []).add(_shown(track));
    }
    final video = <FolderKind, List<TrackTags>>{};
    for (final track in videos?.tracks ?? const <TrackTags>[]) {
      (video[folders.kindOf(track.path)] ??= []).add(_shown(track));
    }
    music.replaceWith([
      ...?audio[FolderKind.music],
      ...?audio[FolderKind.mixed],
    ]);
    books.replaceWith(audio[FolderKind.audiobooks] ?? const []);
    podcasts.replaceWith(audio[FolderKind.podcasts] ?? const []);
    movies.replaceWith(video[FolderKind.movies] ?? const []);
    shows.replaceWith(video[FolderKind.shows] ?? const []);
    otherVideos.replaceWith([
      ...?video[FolderKind.mixed],
      ...?video[FolderKind.videos],
    ]);
    notifyListeners();
  }

  TrackTags _shown(TrackTags track) {
    final folder = folders.folderOf(track.path);
    if (folder == null) return track;
    final named = folderTags(
      track,
      folder: folder,
      kind: folders.kindFor(folder),
      seasonLabel: seasonLabel,
    );
    final saved = _progress[track.path];
    return saved == null ? named : named.withProgress(saved.fraction);
  }

  /// Reads how far the books and episodes were played.
  Future<void> loadProgress() async {
    for (final folder in folders.folders) {
      if (!keepsProgress(folder)) continue;
      try {
        _progress.addAll(
          await progressStore?.call()?.progressWithPrefix(folder) ?? const {},
        );
      } on Object catch (error) {
        Arcane.log(
          "Could not read the saved progress",
          metadata: {"folder": folder, "error": "$error"},
          level: Level.warning,
          module: "LocalFolderViews",
        );
      }
    }
    _update();
  }

  /// What was saved of the file at [path], or null.
  Future<PlaybackProgress?> progressOf(String path) async =>
      _progress[path] ??
      (await progressStore?.call()?.progressWithPrefix(path))?[path];

  /// Keeps [progress] for the file at [path] and shows it. Never throws.
  Future<void> saveProgress(String path, PlaybackProgress progress) async {
    _progress[path] = progress;
    for (final library in [books, podcasts]) {
      if (library.tagsOf(path) case final tags?) {
        library.update(tags.withProgress(progress.fraction));
      }
    }
    try {
      await progressStore?.call()?.saveProgress(path, progress);
    } on Object catch (error) {
      Arcane.log(
        "Could not save the progress",
        metadata: {"location": path, "error": "$error"},
        level: Level.warning,
        module: "LocalFolderViews",
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    local.removeListener(_later);
    videos?.removeListener(_later);
    folders.removeListener(_update);
    music.dispose();
    books.dispose();
    podcasts.dispose();
    movies.dispose();
    shows.dispose();
    otherVideos.dispose();
    super.dispose();
  }
}
