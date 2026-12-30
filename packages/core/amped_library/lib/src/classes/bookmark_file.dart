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
  String get origin => "$type|${_normal(withoutSecrets(server.trim()))}";

  /// The [server] however it is written, with the secrets it may hold: two
  /// sources of one [origin] can differ in it. Never to be shown or written.
  String get fullAddress => _normal(server.trim());

  static String _normal(String address) {
    final uri = Uri.tryParse(address);
    // A parsed address has its scheme and host in lower case.
    final normal = uri == null
        ? address
        : uri.replace(path: uri.path.replaceFirst(_endSlashes, "")).toString();
    return normal.replaceFirst(_endSlashes, "");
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

  /// The file's text. No user name, password or token is in it, but for a
  /// token that is part of a URL's path, which nothing tells from the rest.
  String encode() => const JsonEncoder.withIndent("  ").convert({
    _versionKey: _version,
    "sources": {
      for (final MapEntry(key: id, value: source) in sources.entries)
        id: {"type": source.type, "server": withoutSecrets(source.server)},
    },
    "folders": [
      for (final folder in folders)
        {
          "id": folder.id,
          "name": textWithoutSecrets(folder.name),
          "kind": folder.kind.name,
        },
    ],
    "bookmarks": [
      for (final bookmark in bookmarks)
        {
          "location": withoutSecrets(bookmark.location),
          // An item without a name is titled with its address.
          "title": textWithoutSecrets(bookmark.title),
          "artist": switch (bookmark.artist) {
            final artist? => textWithoutSecrets(artist),
            null => null,
          },
          "duration_ms": bookmark.duration?.inMilliseconds,
          "position_ms": bookmark.position?.inMilliseconds,
          "note": textWithoutSecrets(bookmark.note),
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
      added: _added(read<String>("added")),
      artist: read<String>("artist"),
      duration: length("duration_ms"),
      position: length("position_ms"),
      note: read<String>("note") ?? "",
      folderId: read<int>("folder"),
      origin: _origin(read<String>("origin")),
    );
  }

  /// The time [text] says; now when it says none, or one that can't be: before
  /// 1970, or still to come.
  static DateTime _added(String? text) {
    final now = DateTime.now();
    final added = DateTime.tryParse(text ?? "");
    return added == null ||
            added.isBefore(DateTime.utc(1970)) ||
            added.isAfter(now)
        ? now
        : added.toLocal();
  }

  static String? _origin(String? origin) =>
      origin == null ? null : BookmarkSourceRef.parse(origin)?.origin;
}

/// [address] without the user name, password and tokens it may hold; as it is
/// when it has none or is not a URL. An address inside it, as a podcast's
/// episode has in its source's location, loses its own. A token in a path is
/// not recognized.
String withoutSecrets(String address) {
  final url = address.trimLeft();
  if (_scheme.matchAsPrefix(url) == null) return address;
  final open = _withoutLogins(url, _authority);
  if (_sourceOf(open) case final item?) {
    // Only the source and the item are of use in one.
    return SourceLocation.build(item.sourceId, withoutSecrets(item.itemId));
  }
  return _withoutParameters(open);
}

/// [text], such as a title, with every address in it [withoutSecrets].
String textWithoutSecrets(String text) =>
    // A password that is not escaped may have a space in it.
    _withoutLogins(text, _authorityInText).replaceAllMapped(_word, (match) {
      final word = match[0]!;
      final start = word.indexOf(_scheme);
      return start < 0
          // The end of an address, as a stream may be titled with.
          ? _withoutParameters(word)
          : word.substring(0, start) + withoutSecrets(word.substring(start));
    });

/// [text] without the user name and password of each URL in it, which are
/// looked for in what [authority] matches.
String _withoutLogins(String text, RegExp authority) {
  for (
    var scheme = _scheme.firstMatch(text);
    scheme != null;
    scheme = _scheme.allMatches(text, scheme.end).firstOrNull
  ) {
    final from = scheme.end;
    var rest = text.substring(from);
    for (var end = 0; end >= 0;) {
      final server = authority.matchAsPrefix(rest)![0]!;
      end = server.lastIndexOf("@");
      // What is no host and port is a user name and the start of a password
      // with a `/`, `?` or `#` in it.
      if (end < 0 && !_host.hasMatch(server)) end = rest.indexOf("@");
      rest = rest.substring(end + 1);
    }
    text = text.substring(0, from) + rest;
  }
  return text;
}

/// [address] without the parameters of its query and fragment that hold a
/// credential.
String _withoutParameters(String address) {
  final start = address.indexOf(_parametersStart);
  if (start < 0) return address;
  final parameters = [
    for (final match in _parameter.allMatches(address, start))
      (
        separator: match[1]!,
        text: match[2]!,
        name: _decoded(match[2]!.split("=").first).trim().toLowerCase(),
      ),
  ];
  final names = {for (final parameter in parameters) parameter.name};
  // They are too short to be told from other parameters without the user.
  final signed = names.contains("u") && names.any(_subsonicLogin.contains);
  final kept = StringBuffer(address.substring(0, start));
  // The `?` or `#` of a parameter that was left out, for the one after it.
  String? opening;
  for (final (:separator, :text, :name) in parameters) {
    final opens = separator == "?" || separator == "#";
    if (opens) opening = null;
    if (_isSecret(name) ||
        (signed && (name == "u" || _subsonicLogin.contains(name)))) {
      if (opens) opening = separator;
      continue;
    }
    kept
      ..write(opening ?? separator)
      ..write(_withoutSecretsInValue(text));
    opening = null;
  }
  return kept.toString();
}

/// [parameter] with the address that may be its value [withoutSecrets].
String _withoutSecretsInValue(String parameter) {
  final value = parameter.indexOf("=") + 1;
  if (value == 0) return parameter;
  final address = _decoded(parameter.substring(value));
  final open = withoutSecrets(address);
  return open == address
      ? parameter
      : parameter.substring(0, value) + Uri.encodeQueryComponent(open);
}

bool _isSecret(String name) =>
    Redaction.secretParameters.contains(name) ||
    _signingParameters.contains(name) ||
    name.startsWith("x-amz-") ||
    name.startsWith("x-goog-");

/// The source and item [location] names, or null when it names none.
({String sourceId, String itemId})? _sourceOf(String location) {
  try {
    return SourceLocation.parse(location);
  } on FormatException {
    // Escapes that are not UTF-8.
    return null;
  }
}

/// [text] unescaped; as it is when its escapes are not valid.
String _decoded(String text) {
  try {
    return Uri.decodeQueryComponent(text);
  } on ArgumentError {
    return text;
  } on FormatException {
    return text;
  }
}

final _scheme = RegExp("[a-z][a-z0-9+.-]*://", caseSensitive: false);
final _authority = RegExp("[^/?#]*");
final _authorityInText = RegExp(r"[^/?#\s]*");

/// A host, with its port if it has one.
final _host = RegExp(r"^(\[[^\]]*\]|[^:]*)(:\d+)?$");
final _word = RegExp(r"\S+");
final _parametersStart = RegExp("[?#]");
final _parameter = RegExp("([?#&;])([^?#&;]*)");

/// Subsonic's token, salt and password.
const _subsonicLogin = {"t", "s", "p"};

/// What else signs an address, beside [Redaction.secretParameters]. A log keeps
/// these: they are common names there.
const _signingParameters = {"auth", "key", "sig", "jwt"};
