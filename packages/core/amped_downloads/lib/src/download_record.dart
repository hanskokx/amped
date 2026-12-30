import "package:flutter/foundation.dart";

/// Where a download is.
enum DownloadStatus {
  /// Waiting for a free slot.
  queued,

  /// Being fetched.
  downloading,

  /// Stopped by the user, with what was fetched kept to continue from.
  paused,

  /// Saved on disk; playable offline.
  done,

  /// Gave up; [DownloadRecord.error] says why.
  failed,
}

/// What to download: one remote item.
@immutable
class DownloadRequest {
  const DownloadRequest({
    required this.location,
    required this.title,
    required this.group,
    this.groupName,
    this.extension,
    this.auto = false,
    this.podcast = false,
  });

  /// The item's `amped-source://` location, which names the download.
  final String location;
  final String title;

  /// What the item belongs to (its source id), for deleting by podcast.
  final String group;

  /// The name of the group, for the list of downloads.
  final String? groupName;

  /// The file extension, without the dot, when the caller knows it.
  final String? extension;

  /// Whether the download was started by a podcast's automatic downloading,
  /// which may delete it again to keep only the newest episodes.
  final bool auto;

  /// Whether the item is a podcast episode (not music), to list it apart.
  final bool podcast;
}

/// One download and what is known of it. Saved with the queue.
@immutable
class DownloadRecord {
  const DownloadRecord({
    required this.location,
    required this.title,
    required this.group,
    required this.fileName,
    required this.status,
    required this.added,
    this.groupName,
    this.auto = false,
    this.podcast = false,
    this.bytes = 0,
    this.totalBytes,
    this.error,
  });

  factory DownloadRecord.fromJson(Map<String, dynamic> json) => DownloadRecord(
    location: json["location"] as String,
    title: json["title"] as String? ?? "",
    group: json["group"] as String? ?? "",
    groupName: json["groupName"] as String?,
    fileName: json["fileName"] as String,
    status: DownloadStatus.values.firstWhere(
      (status) => status.name == json["status"],
      orElse: () => DownloadStatus.queued,
    ),
    added: DateTime.fromMillisecondsSinceEpoch(json["added"] as int? ?? 0),
    auto: json["auto"] as bool? ?? false,
    podcast: json["podcast"] as bool? ?? false,
    bytes: json["bytes"] as int? ?? 0,
    totalBytes: json["totalBytes"] as int?,
    error: json["error"] as String?,
  );

  final String location;
  final String title;
  final String group;
  final String? groupName;

  /// The file's name inside the downloads folder.
  final String fileName;
  final DownloadStatus status;
  final DateTime added;
  final bool auto;

  /// Whether the item is a podcast episode, not music.
  final bool podcast;

  /// How much is on disk (all of it once [status] is done).
  final int bytes;

  /// The size when the server said it.
  final int? totalBytes;

  /// Why the download failed, in words for the user. They may name a source, so
  /// they are never logged.
  final String? error;

  bool get isDone => status == DownloadStatus.done;

  /// How far along, 0 to 1, or null when the size isn't known.
  double? get progress {
    if (isDone) return 1;
    final total = totalBytes;
    return total == null || total <= 0 ? null : (bytes / total).clamp(0, 1);
  }

  DownloadRecord copyWith({
    DownloadStatus? status,
    int? bytes,
    int? totalBytes,
    String? error,
    bool clearError = false,
  }) => DownloadRecord(
    location: location,
    title: title,
    group: group,
    groupName: groupName,
    fileName: fileName,
    status: status ?? this.status,
    added: added,
    auto: auto,
    podcast: podcast,
    bytes: bytes ?? this.bytes,
    totalBytes: totalBytes ?? this.totalBytes,
    error: clearError ? null : error ?? this.error,
  );

  Map<String, dynamic> toJson() => {
    "location": location,
    "title": title,
    "group": group,
    "groupName": groupName,
    "fileName": fileName,
    "status": status.name,
    "added": added.millisecondsSinceEpoch,
    "auto": auto,
    "podcast": podcast,
    "bytes": bytes,
    "totalBytes": totalBytes,
    "error": error,
  };
}
