import "package:flutter/foundation.dart";

import "download_record.dart";

/// What the app asks of offline downloads. It notifies when any download
/// changes (progress included).
abstract interface class DownloadService implements Listenable {
  /// Every download, newest first.
  List<DownloadRecord> get records;

  /// The download of [location], or null when there is none.
  DownloadRecord? recordOf(String location);

  /// Whether [location] has a finished offline copy.
  bool isDownloaded(String location);

  /// The file to play instead of streaming [location], or null when there is
  /// no finished copy (or its file is gone).
  String? localPathOf(String location);

  /// The space the downloads take, in bytes.
  int get totalBytes;

  /// Queues [requests]; those already downloaded or queued are skipped.
  Future<void> enqueue(Iterable<DownloadRequest> requests);

  /// Stops and forgets a download that isn't finished.
  Future<void> cancel(String location);

  /// Stops a download that is queued or running, keeping what was fetched.
  Future<void> pause(String location);

  /// Continues a paused download from where it stopped.
  Future<void> resume(String location);

  /// Tries a failed download again.
  Future<void> retry(String location);

  /// Forgets the downloads at once. Their files are deleted when nothing
  /// plays them: until then they wait in a queue, which survives a restart.
  Future<void> remove(Iterable<String> locations);

  /// Tells whether [location] is being played, so that its file is kept.
  bool Function(String location)? get inUse;
  set inUse(bool Function(String location)? value);

  /// Deletes every download.
  Future<void> removeAll();

  /// Keeps only the [keep] newest of the automatic downloads of [group]:
  /// [newestFirst] lists the locations of the group's episodes, newest first.
  /// Manual downloads are never touched.
  Future<void> keepNewest(String group, int keep, List<String> newestFirst);
}
