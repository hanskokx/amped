import "dart:convert";

import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart";

import "bookmark.dart";

/// What a [BookmarkFile] says of a source, so that another device can tell
/// which of its own is the same: the kind of source and its server's address.
@immutable
class BookmarkSourceRef {
  const BookmarkSourceRef({required this.type, required this.server});

  /// Reads an [origin]; null when [text] is none.
  static BookmarkSourceRef? parse(String text) {
    final bar = text.indexOf("|");
    return bar <= 0
        ? null
        : BookmarkSourceRef(
            type: text.substring(0, bar),
            server: text.substring(bar + 1),
          );
  }

  /// The name of the source's `RemoteSourceType`.
  final String type;
  final String server;

  /// The same for every source of this [type] on this [server], however the
  /// address is written: `plex|https://music.example.com`. It holds no login.
  String get origin {
    final address = withoutSecrets(server.trim());
    final uri = Uri.tryParse(address);
    // A parsed address has its scheme and host in lower case.
    final normal = uri == null
        ? address
        : uri.replace(path: uri.path.replaceFirst(_endSlashes, "")).toString();
    return "$type|${normal.replaceFirst(_endSlashes, "")}";
  }

  static final _endSlashes = RegExp(r"/+$");
}

/// Bookmarks as they are written to a file, to be read on this device or
/// another.
@immutable
class BookmarkFile {
  const BookmarkFile({
    required this.sources,
    required this.folders,
    required this.bookmarks,
  });

  /// The version of the format, under the key that names the format.
  static const _version = 1;
  static const _versionKey = "amped_bookmarks";

  /// The sources the bookmarks are of, by the id their locations name.
  final Map<String, BookmarkSourceRef> sources;
  final List<BookmarkFolder> folders;

  /// In a folder by its id in [folders].
  final List<Bookmark> bookmarks;

  /// The file's text. No user name, password or token is in it.
  String encode() => const JsonEncoder.withIndent("  ").convert({
    _versionKey: _version,
    "sources": {
      for (final MapEntry(key: id, value: source) in sources.entries)
        id: {"type": source.type, "server": withoutSecrets(source.server)},
    },
    "folders": [
      for (final folder in folders)
        {"id": folder.id, "name": folder.name, "kind": folder.kind.name},
    ],
    "bookmarks": [
      for (final bookmark in bookmarks)
        {
          "location": withoutSecrets(bookmark.location),
          // An item without a name is titled with its address.
          "title": withoutSecrets(bookmark.title),
          "artist": bookmark.artist,
          "duration_ms": bookmark.duration?.inMilliseconds,
          "position_ms": bookmark.position?.inMilliseconds,
          "note": bookmark.note,
          "folder": bookmark.folderId,
          "kind": bookmark.kind.name,
          "added": bookmark.added.toUtc().toIso8601String(),
          "origin": _origin(bookmark.origin),
        },
    ],
  });

  /// Reads a file's [text]; null when it is not a bookmark file, is cut off or
  /// is of a newer version. An entry that can't be used is left out.
  static BookmarkFile? decode(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (json case {
      _versionKey: _version,
      "bookmarks": final List<dynamic> bookmarks,
    }) {
      return BookmarkFile(
        sources: {
          if (json["sources"] case final Map<String, dynamic> sources)
            for (final MapEntry(key: id, :value) in sources.entries)
              if (value case {
                "type": final String type,
                "server": final String server,
              })
                id: BookmarkSourceRef(type: type, server: server),
        },
        folders: [
          if (json["folders"] case final List<dynamic> folders)
            for (final folder in folders)
              if (folder
                  case {
                    "id": final int id,
                    "name": final String name,
                    "kind": final String kind,
                  }
                  when _kinds.containsKey(kind))
                BookmarkFolder(id, name, _kinds[kind]!),
        ],
        bookmarks: [
          for (final bookmark in bookmarks)
            if (bookmark
                case {
                  "location": final String location,
                  "kind": final String kind,
                }
                when _isUsable(location) && _kinds.containsKey(kind))
              _bookmark(bookmark, location, _kinds[kind]!),
        ],
      );
    }
    return null;
  }

  static bool _isUsable(String location) => SourceLocation.isSource(location)
      ? _sourceOf(location) != null
      : location.isNotEmpty;

  static final _kinds = BookmarkKind.values.asNameMap();

  static Bookmark _bookmark(
    Map<dynamic, dynamic> json,
    String location,
    BookmarkKind kind,
  ) {
    T? read<T>(String key) => switch (json[key]) {
      final T value => value,
      _ => null,
    };
    Duration? length(String key) => switch (json[key]) {
      final int ms when ms >= 0 => Duration(milliseconds: ms),
      _ => null,
    };
    return Bookmark(
      location: location,
      title: read<String>("title") ?? location,
      kind: kind,
      added:
          DateTime.tryParse(read<String>("added") ?? "")?.toLocal() ??
          DateTime.now(),
      artist: read<String>("artist"),
      duration: length("duration_ms"),
      position: length("position_ms"),
      note: read<String>("note") ?? "",
      folderId: read<int>("folder"),
      origin: _origin(read<String>("origin")),
    );
  }

  static String? _origin(String? origin) =>
      origin == null ? null : BookmarkSourceRef.parse(origin)?.origin;
}

/// [address] without the user name, password and tokens it may hold; as it is
/// when it has none or is not a URL. An address inside a source's location, as
/// a podcast's episode has, loses its own.
String withoutSecrets(String address) {
  if (!_scheme.hasMatch(address)) return address;
  if (SourceLocation.isSource(address)) {
    final parsed = _sourceOf(address);
    if (parsed == null) return address;
    final item = withoutSecrets(parsed.itemId);
    return item == parsed.itemId
        ? address
        : SourceLocation.build(parsed.sourceId, item);
  }
  final open = address.replaceFirstMapped(_login, (match) => match[1]!);
  return open.replaceFirstMapped(_query, (match) {
    final parameters = match[1]!.split(_separator);
    final names = {for (final parameter in parameters) _nameOf(parameter)};
    // Subsonic's user is told from another `u` by the login beside it.
    final signed = names.contains("u") && names.any(_subsonicLogin.contains);
    final kept = [
      for (final parameter in parameters)
        if (_nameOf(parameter) case final name
            when !secretParameters.contains(name) &&
                !_subsonicLogin.contains(name) &&
                !(signed && name == "u"))
          parameter,
    ];
    if (kept.length == parameters.length) return match[0]!;
    return kept.isEmpty ? "" : "?${kept.join("&")}";
  });
}

/// The source and item [location] names, or null when it names none.
({String sourceId, String itemId})? _sourceOf(String location) {
  try {
    return SourceLocation.parse(location);
  } on FormatException {
    // Escapes that are not UTF-8.
    return null;
  }
}

String _nameOf(String parameter) {
  final name = parameter.split("=").first;
  try {
    return Uri.decodeQueryComponent(name).toLowerCase();
  } on ArgumentError {
    return name.toLowerCase();
  } on FormatException {
    return name.toLowerCase();
  }
}

final _scheme = RegExp(r"^[a-z][a-z0-9+.-]*://", caseSensitive: false);
final _login = RegExp(r"^([a-z][a-z0-9+.-]*://)[^/?#]*@", caseSensitive: false);
final _query = RegExp(r"\?([^#]*)");
final _separator = RegExp("[&;]");

/// Subsonic's token, salt and password.
const _subsonicLogin = {"t", "s", "p"};
