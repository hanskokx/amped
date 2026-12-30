import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;

import "download_record.dart";
import "download_service.dart";
import "download_settings.dart";
import "downloader.dart";

/// Downloads remote items into a folder, a few at a time, and remembers the
/// queue across restarts.
///
/// Where the folder is: the app passes [directory] (the application support
/// folder on every platform, so the system doesn't clear it and iOS doesn't
/// back it up as user data). Downloads run while the app runs; one that was
/// cut short by quitting is queued again on [restore] and continues from the
/// partial file where the server allows it.
class DownloadManager extends ChangeNotifier implements DownloadService {
  DownloadManager({
    required this.store,
    required this.directory,
    required this.urlOf,
    Downloader? downloader,
    this.maxConcurrent = 2,
    this.settings,
    this.isMetered,
    this.describeError,
  }) : _downloader = downloader ?? HttpDownloader() {
    settings?.addListener(_pump);
  }

  /// Where the queue is saved.
  final KeyValueStore store;

  /// The downloads folder, made when needed.
  final Future<Directory> Function() directory;

  /// The URL to fetch for a location, signed for now.
  final Future<String> Function(String location) urlOf;

  final int maxConcurrent;

  /// What holds downloads back; null holds none.
  final DownloadSettings? settings;

  /// Whether the connection is one data is paid for on; null where the
  /// device can't say.
  final Future<bool> Function()? isMetered;

  /// What the user reads about a download that failed with an error, which is
  /// kept as [DownloadRecord.error]. Null keeps the error's own text.
  final String Function(Object error)? describeError;

  /// How long a held download waits before the connection is asked about
  /// again.
  static const meteredRetry = Duration(seconds: 30);

  Timer? _meteredTimer;

  static const storeKey = "downloads.queue";
  static const pendingKey = "downloads.pending";

  /// How long a file that is still in use waits before the next try.
  static const pendingRetry = Duration(seconds: 15);

  final Downloader _downloader;
  final Map<String, DownloadRecord> _records = {};
  final Set<String> _active = {};
  final Set<String> _cancelled = {};
  final Set<String> _pausing = {};
  Directory? _folder;

  /// Files to delete once nothing plays them: location to file name.
  final Map<String, String> _pending = {};
  Timer? _pendingTimer;
  bool _sweeping = false;

  @override
  bool Function(String location)? inUse;
  bool _disposed = false;
  int _counter = 0;

  @override
  List<DownloadRecord> get records =>
      _records.values.toList()..sort((a, b) => b.added.compareTo(a.added));

  @override
  DownloadRecord? recordOf(String location) => _records[location];

  @override
  bool isDownloaded(String location) => _records[location]?.isDone ?? false;

  @override
  String? localPathOf(String location) {
    final record = _records[location];
    final folder = _folder;
    if (record == null || !record.isDone || folder == null) return null;
    final path = p.join(folder.path, record.fileName);
    return File(path).existsSync() ? path : null;
  }

  @override
  int get totalBytes =>
      _records.values.fold(0, (sum, record) => sum + record.bytes);

  /// Loads the saved queue; downloads that were running are queued again, and
  /// finished ones whose file is gone are forgotten.
  Future<void> restore() async {
    _folder = await directory();
    await _folder!.create(recursive: true);
    final saved = store.getString(storeKey);
    if (saved != null) {
      try {
        for (final entry in jsonDecode(saved) as List<dynamic>) {
          var record = DownloadRecord.fromJson(entry as Map<String, dynamic>);
          final file = File(p.join(_folder!.path, record.fileName));
          if (record.isDone && !file.existsSync()) continue;
          if (record.status == DownloadStatus.downloading) {
            record = record.copyWith(status: DownloadStatus.queued);
          }
          _records[record.location] = record;
        }
      } on Object {
        // An unreadable queue is started over; the files stay for the next
        // sweep below.
        _records.clear();
      }
    }
    try {
      final pending = store.getString(pendingKey);
      if (pending != null) {
        _pending.addAll((jsonDecode(pending) as Map).cast<String, String>());
      }
    } on Object {
      _pending.clear();
    }
    await _sweep();
    notifyListeners();
    _pump();
    // Without waiting: the files are deleted as the app goes on.
    unawaited(deletePending());
  }

  /// Deletes the queued files that nothing plays, one at a time so that the
  /// app stays responsive, and tries again later for those that are in use
  /// or locked.
  Future<void> deletePending() async {
    final folder = _folder;
    if (_sweeping || folder == null) return;
    _sweeping = true;
    try {
      for (final MapEntry(key: location, value: name)
          in _pending.entries.toList()) {
        if (_disposed) return;
        if (inUse?.call(location) ?? false) continue;
        final file = File(p.join(folder.path, name));
        await _delete(file);
        if (!file.existsSync()) _pending.remove(location);
        // Let the app draw between files.
        await Future<void>.delayed(Duration.zero);
      }
      await store.setString(pendingKey, jsonEncode(_pending));
    } finally {
      _sweeping = false;
    }
    _pendingTimer?.cancel();
    _pendingTimer = null;
    if (_pending.isNotEmpty && !_disposed) {
      _pendingTimer = Timer(pendingRetry, () => unawaited(deletePending()));
    }
  }

  /// Deletes files in the folder that no record names.
  Future<void> _sweep() async {
    final known = {for (final r in _records.values) r.fileName};
    await for (final entry in _folder!.list()) {
      if (entry is! File) continue;
      final name = p.basename(entry.path);
      if (!known.contains(name) && !known.contains(p.withoutExtension(name))) {
        await _delete(entry);
      }
    }
  }

  Future<void> _save() => store.setString(
    storeKey,
    jsonEncode([for (final r in _records.values) r.toJson()]),
  );

  void _update(DownloadRecord record, {bool save = true}) {
    _records[record.location] = record;
    if (save) unawaited(_save());
    if (!_disposed) notifyListeners();
  }

  String _fileNameFor(DownloadRequest request) {
    final extension = (request.extension ?? "").replaceAll(".", "");
    final id = "${DateTime.now().microsecondsSinceEpoch}-${_counter++}";
    return extension.isEmpty ? id : "$id.$extension";
  }

  @override
  Future<void> enqueue(Iterable<DownloadRequest> requests) async {
    _folder ??= await directory();
    await _folder!.create(recursive: true);
    for (final request in requests) {
      final existing = _records[request.location];
      if (existing != null && existing.status != DownloadStatus.failed) {
        continue;
      }
      _records[request.location] = DownloadRecord(
        location: request.location,
        title: request.title,
        group: request.group,
        groupName: request.groupName,
        fileName: existing?.fileName ?? _fileNameFor(request),
        status: DownloadStatus.queued,
        added: DateTime.now(),
        auto: request.auto,
        podcast: request.podcast,
      );
    }
    await _save();
    if (!_disposed) notifyListeners();
    _pump();
  }

  bool _waits(DownloadRecord record) =>
      record.status == DownloadStatus.queued &&
      !_active.contains(record.location);

  void _pump() {
    if (_disposed) return;
    final metered = isMetered;
    if (metered == null ||
        !(settings?.wifiOnly ?? false) ||
        !_records.values.any(_waits)) {
      _start();
      return;
    }
    unawaited(
      metered().then((paid) {
        _meteredTimer?.cancel();
        if (_disposed) return;
        if (paid) {
          _meteredTimer = Timer(meteredRetry, _pump);
        } else {
          _start();
        }
      }),
    );
  }

  /// Starts what waits, as far as there is room for it.
  void _start() {
    if (_disposed) return;
    final limit = settings?.limitBytes ?? 0;
    for (final record in _records.values.toList()) {
      if (_active.length >= maxConcurrent) return;
      // What the app fetches on its own stops at the limit.
      if (limit > 0 && record.auto && totalBytes >= limit) continue;
      if (_waits(record)) {
        _active.add(record.location);
        unawaited(_run(record));
      }
    }
  }

  Future<void> _run(DownloadRecord queued) async {
    final location = queued.location;
    final target = File(p.join(_folder!.path, queued.fileName));
    _update(queued.copyWith(status: DownloadStatus.downloading));
    try {
      final url = await urlOf(location);
      final size = await _downloader.fetch(
        Uri.parse(url),
        target,
        onProgress: (received, total) {
          final current = _records[location];
          if (current == null) return;
          _update(
            current.copyWith(bytes: received, totalBytes: total),
            save: false,
          );
        },
        isCancelled: () =>
            _cancelled.contains(location) ||
            _pausing.contains(location) ||
            _disposed,
      );
      final current = _records[location];
      if (current != null && !_cancelled.contains(location)) {
        _update(
          current.copyWith(
            status: DownloadStatus.done,
            bytes: size,
            totalBytes: size,
            clearError: true,
          ),
        );
      }
    } on DownloadCancelled {
      // Removed or cancelled meanwhile; the file goes with the record. A
      // paused one keeps its file, to continue from.
      final current = _records[location];
      if (current != null && !_cancelled.contains(location)) {
        _update(
          current.copyWith(
            status: _pausing.contains(location)
                ? DownloadStatus.paused
                : DownloadStatus.queued,
          ),
        );
      }
    } on Object catch (error) {
      final current = _records[location];
      if (current != null && !_cancelled.contains(location)) {
        _update(
          current.copyWith(
            status: DownloadStatus.failed,
            error: describeError?.call(error) ?? "$error",
          ),
        );
      }
    } finally {
      _active.remove(location);
      _pausing.remove(location);
      if (_cancelled.remove(location)) await _delete(target);
      _pump();
    }
  }

  Future<void> _delete(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Already gone or locked; the next sweep deals with it.
    }
  }

  @override
  Future<void> cancel(String location) => remove([location]);

  @override
  Future<void> pause(String location) async {
    final record = _records[location];
    if (record == null) return;
    if (_active.contains(location)) {
      // Stops at the next chunk, and is marked paused then.
      _pausing.add(location);
      _update(record.copyWith(status: DownloadStatus.paused), save: false);
    } else if (record.status == DownloadStatus.queued) {
      _update(record.copyWith(status: DownloadStatus.paused));
    }
  }

  @override
  Future<void> resume(String location) async {
    final record = _records[location];
    if (record == null || record.status != DownloadStatus.paused) return;
    if (_pausing.remove(location)) {
      // Not yet stopped: it just goes on.
      _update(record.copyWith(status: DownloadStatus.downloading));
      return;
    }
    _update(record.copyWith(status: DownloadStatus.queued));
    _pump();
  }

  @override
  Future<void> retry(String location) async {
    final record = _records[location];
    if (record == null || record.status != DownloadStatus.failed) return;
    _update(record.copyWith(status: DownloadStatus.queued, clearError: true));
    _pump();
  }

  @override
  Future<void> remove(Iterable<String> locations) async {
    for (final location in locations.toList()) {
      final record = _records.remove(location);
      if (record == null) continue;
      if (_active.contains(location)) {
        _cancelled.add(location);
      } else if (_folder != null) {
        // The file goes into the queue, and is deleted when nothing plays it.
        _pending[location] = record.fileName;
      }
    }
    await _save();
    if (!_disposed) notifyListeners();
    // Room may have been made for what the limit held.
    _pump();
    await deletePending();
  }

  @override
  Future<void> removeAll() => remove(_records.keys);

  @override
  Future<void> keepNewest(
    String group,
    int keep,
    List<String> newestFirst,
  ) async {
    final rank = {
      for (final (index, location) in newestFirst.indexed) location: index,
    };
    final stale = [
      for (final record in _records.values)
        if (record.group == group &&
            record.auto &&
            (rank[record.location] ?? newestFirst.length) >= keep)
          record.location,
    ];
    if (stale.isNotEmpty) await remove(stale);
  }

  @override
  void dispose() {
    _disposed = true;
    _pendingTimer?.cancel();
    _meteredTimer?.cancel();
    settings?.removeListener(_pump);
    super.dispose();
  }
}
