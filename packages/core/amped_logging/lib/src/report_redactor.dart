import "redact.dart";

/// Takes what is private out of a bug report, which is posted in public: file
/// names, folder paths, addresses and credentials.
///
/// Free text does not say where a path or a file name ends, so everything
/// that may belong to one goes, often the rest of the line. Use one redactor
/// for a whole report: a file keeps its number for as long as it lives.
///
/// A name on its own, such as `Holiday` or `Living room`, looks like any other
/// word, so only its key can tell. In [metadata] these keys, their plurals and
/// longer names that end in one (`sourcePath`) have their value replaced whole:
///
/// - `path`, `file`, `folder`, `directory`, `location`: where the user keeps
///   things, and what they are called.
/// - `url`, `uri`, `link`, `host`, `address`, `server`: whose server it is, and
///   how to reach it.
/// - `title`, `album`, `artist`, `podcast`, `episode`, `station`, `playlist`:
///   what the user listens to. Track titles are not logged at all.
/// - `disc`, `release`: identifiers that name an album to anyone who looks
///   them up.
/// - `name`, `user`, `username`, `filename`, `hostname`, `device`, `source`,
///   `preset`: names that the user, their files or their devices were given.
/// - `message`: text from elsewhere, such as the cast library's, which names
///   devices.
///
/// `skin` and `script` keep their value: a skin's error cannot be fixed without
/// it. Log such a name under those keys, never under `name`.
class ReportRedactor {
  /// The number of each file named so far.
  final Map<String, int> _files = {};

  /// [input] with every path, file name, address and credential in it replaced
  /// by a placeholder. Stack frames in Dart code stay as they are.
  String text(String input) => redact(input).replaceAllMapped(
    _lines,
    (line) => _frame.hasMatch(line[0]!) ? line[0]! : _line(line[0]!),
  );

  /// [input] with every value, at any depth, passed through [text]. A value
  /// under a private key, as listed on the class, is replaced whole, and one under
  /// `skin` or `script` keeps its name, without the folder it is in.
  Map<String, Object?> metadata(Map<String, Object?> input) => _map(input);

  static const String _path = "<path>";
  static const String _url = "<url>";
  static const String _host = "<host>";
  static const String _name = "<name>";

  /// The keys of places, whose value is replaced whole in [metadata] and in
  /// text, on their own or ending a longer name such as `sourcePath` or
  /// `cache_folder`.
  static const List<String> _privateKeys = [
    "path",
    "file",
    "folder",
    "directory",
    "location",
    "url",
    "uri",
    "link",
    "host",
    "address",
    "server",
  ];

  /// The keys of names that are replaced whole in [metadata] and in text.
  static const List<String> _nameKeys = [
    "title",
    "album",
    "artist",
    "podcast",
    "episode",
    "station",
    "device",
    "username",
    "filename",
    "hostname",
  ];

  /// The keys of names that are replaced whole in [metadata] only: in the text
  /// of an exception these words mean other things.
  static const List<String> _metadataKeys = [
    "name",
    "user",
    "source",
    "playlist",
    "preset",
    "disc",
    "release",
    "message",
  ];

  /// The extensions that mark a file name: audio, video, playlists, skins,
  /// presets, images, and the text and archives kept beside them.
  static const String _extensions =
      "mp3|mp2|wav|ogg|oga|opus|flac|spx|ape|mac|mpc|mp\\+|mpp|wv|tta|tak|"
      "m4a|m4b|m4p|aac|wma|aiff?|alac|dsf|dff|mka|mid|midi|kar|mod|xm|s3m|it|"
      "avi|mpe?g|m2v|mp4|m4v|mkv|webm|mov|wmv|asf|flv|nsv|ogv|3gp|ts|m2ts|vob|"
      "m3u8?|pls|cue|asx|xspf|wpl|"
      "ampskin|wsz|wal|zip|tar|tgz|gz|tbz2?|bz2|rar|7z|ttf|otf|"
      "milk|eqf|q1|avs|"
      "png|jpe?g|gif|bmp|webp|ico|cur|svg|tiff?|heic|avif|"
      "iso|bin|srt|vtt|lrc|txt|nfo|pdf|docx?|part";

  /// The ordinary words of a log line. A file name starts at the first word
  /// that is not one of them.
  static const Set<String> _ordinaryWords = {
    ...{"could", "can", "cannot", "can't", "couldn't", "failed", "unable"},
    ...{"not", "to", "from", "for", "in", "at", "with", "and", "or", "then"},
    ...{"the", "was", "is", "no", "as", "than", "after", "before", "because"},
    ...{"decode", "decoding", "open", "opening", "read", "reading", "write"},
    ...{"writing", "load", "loading", "play", "playing", "parse", "parsing"},
    ...{"save", "saving", "find", "delete", "rename", "copy", "move", "scan"},
    ...{"import", "export", "convert", "file", "files", "skin", "playlist"},
    ...{"track", "image", "cover", "tags", "error", "invalid", "unsupported"},
  };

  static final RegExp _lines = RegExp(r"[^\r\n]+");

  /// A stack frame in a package or the SDK, as the VM or `stack_trace` prints
  /// it. It names code only.
  static final RegExp _frame = RegExp(
    r"""^\s*(?:#\d+\s+[^/\\:'"()]+ \((?:package|dart):[\w./-]+(?::\d+){0,2}\)"""
    r"""|(?:package|dart):[\w./-]+ \d+(?::\d+)?\s+[^/\\:'"()]+)\s*$""",
  );

  /// References to code that look like an address or a path.
  static final RegExp _code = RegExp(
    r"\b(?:package|dart):\w[\w./-]*(?::\d+)*"
    r"|(?<=\()[\w$]+\.cc:\d+(?=\))"
    r"|(?<![\w./\\-])[\w$]+\.(?:dart|kt|java|swift|cpp|maki|xml):\d+(?::\d+)?"
    r"|(?<=\bon channel )[\w.-]+(?:/[\w.-]+)*",
  );

  /// A key of [_privateKeys] or [_nameKeys] in text and the `:` or `=` after it.
  static final String _keyPattern =
      "(?:${_ending([..._privateKeys, ..._nameKeys])}|host lookup|Command)s?";

  static final RegExp _wholeKey = RegExp(
    "^(?:${_ending([..._privateKeys, ..._nameKeys, ..._metadataKeys])})s?\$",
  );

  /// Matches any of [keys], or a longer name that ends in one.
  static String _ending(List<String> keys) {
    final String lower = keys.join("|");
    final String capital = [
      for (final String key in keys)
        "${key[0].toUpperCase()}${key.substring(1)}",
    ].join("|");
    return "(?:\\w*_)?(?:$lower)|\\w*(?:$capital)"
        "|\\w*(?:${lower.toUpperCase()})";
  }

  /// The places a private value can start.
  static final RegExp _start = RegExp(
    "(?<![\\p{L}\\p{N}_])(?<key>$_keyPattern)[\"']?\\s*[:=](?!//)\\s*"
    r"|(?<url>(?<![\p{L}\p{N}_+.-])[A-Za-z][\w+.-]*://)"
    r"|(?<drive>(?<![\p{L}\p{N}])[A-Za-z]:[\\/])"
    r"|(?<slash>[\\/]+|%2F|%5C)",
    unicode: true,
  );

  /// What may stand between a word and the path that follows it.
  static final RegExp _opening = RegExp(r"""[\s'"`“‘«(\[{<=:,;|>]""");

  static final RegExp _quote = RegExp("['\"`]");

  /// Where an unquoted value ends before the end of its line: at what a Dart
  /// exception adds, or at another private key, whose value goes too.
  static final String _endPattern =
      " \\(OS Error|, (?:$_keyPattern|errno|port)\\s*[:=]";

  static final RegExp _end = RegExp(_endPattern);

  /// Words with a slash that are not paths.
  static final RegExp _slashedWord = RegExp(
    r"^(?:(?:audio|video|image|text|application)/(?:x-[\w.-]+|mpeg|mpegurl|mp4"
    r"|aac|ogg|opus|flac|wav|webm|png|jpeg|gif|webp|plain|html|json|xml"
    r"|octet-stream)|\d+(?:/\d+)+|HTTP/\d(?:\.\d)?|TCP/IP|I/O|n/a|and/or"
    r"|read/write)$",
  );

  /// How a Bloc's change of a private field is logged: without its value.
  static final RegExp _change = RegExp(
    r"(?:none|set|true|false)→(?:none|set|true|false)(?=, |$)",
  );

  static final RegExp _word = RegExp(r"\S+");

  /// Punctuation around a word, quotes excepted.
  static final RegExp _brackets = RegExp(r"^[(\[{<]+");
  static final RegExp _trailing = RegExp(r"""[:,;.!?)\]}>'"`]+$""");
  static final RegExp _exceptionName = RegExp(
    r"^[A-Z]\w*(?:Exception|Error|Failure):?$",
  );

  static final RegExp _fileEnd = RegExp(
    "(?:\\.(?:$_extensions))+(?![\\p{L}\\p{N}_])",
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _lastExtension = RegExp(
    "\\.(?:$_extensions)\$",
    caseSensitive: false,
  );

  /// Clock times and durations, which look like addresses.
  static final RegExp _time = RegExp(
    r"^(?:\d{4}-\d\d-\d\dT\d\d|\d+):\d\d(?::\d\d)?$",
  );

  static const String _topLevelDomains =
      "local|localdomain|lan|home|internal|intranet|corp|private|arpa|onion|"
      "com|net|org|edu|gov|io|dev|app|me|tv|co|info|biz|xyz|cloud|online|site|"
      "club|fm|link|live|stream|music|audio|media|radio|page|tech|space|"
      "uk|de|fr|nl|eu|ch|at|se|no|fi|dk|it|es|pt|pl|cz|sk|hu|ro|gr|ru|ua|tr|"
      "jp|cn|kr|tw|hk|sg|in|au|nz|ca|us|br|mx|ar|cl|za|il|be|ie|is|cc|to|sh";

  /// User names with a host, IPv6 and IPv4 addresses, a host with a port, a
  /// domain name, and whatever a connection is made to.
  static final RegExp _hosts = RegExp(
    r"""(?<![^\s'"(<,;=@])[^\s'"(<,;=@]+@\[?[\p{L}\p{N}][\p{L}\p{N}_.:-]*"""
    r"|(?<![\p{L}\p{N}_:.])\[?(?:[0-9A-Fa-f]{0,4}:){2,7}"
    r"(?:(?:\d{1,3}\.){3}\d{1,3}|[0-9A-Fa-f]{0,4})(?:%\w+)?(?:\](?::\d+)?)?"
    r"(?![\p{L}\p{N}_:])"
    r"|(?<![\p{N}.])(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?(?!\p{N})"
    r"|(?<![\p{L}\p{N}_.:-])(?=[\p{N}_.-]*\p{L})"
    r"[\p{L}\p{N}_-]+(?:\.[\p{L}\p{N}_-]+)*:\d{2,5}(?!\p{N})"
    "|(?<![\\p{L}\\p{N}_.-])(?:[\\p{L}\\p{N}_-]+\\.)+"
    "(?:$_topLevelDomains)(?::\\d+)?(?![\\p{L}\\p{N}_-]|\\.[\\p{L}\\p{N}_])"
    r"""|(?<=\b[Cc]onnect(?:ed|ing|ion)? to ['"]?)[^\s'",;:)]+""",
    unicode: true,
  );

  /// A character that stands for a placeholder while a line is worked on, so
  /// that no later step reads the placeholder as text.
  static final RegExp _marks = RegExp("[\uE000-\uF8FF]");

  static const int _firstMark = 0xE000;
  static const int _lastMark = 0xF8FF;

  /// One line with everything private replaced.
  String _line(String input) {
    final List<String> hidden = [];
    String hide(String placeholder) {
      final int known = hidden.indexOf(placeholder);
      if (known >= 0) return String.fromCharCode(_firstMark + known);
      if (_firstMark + hidden.length > _lastMark) return "";
      hidden.add(placeholder);
      return String.fromCharCode(_firstMark + hidden.length - 1);
    }

    String show(String text) => text.replaceAllMapped(
      _marks,
      (mark) => hidden[mark[0]!.codeUnitAt(0) - _firstMark],
    );

    String line = input
        .replaceAll(_marks, "")
        .replaceAllMapped(_code, (code) => hide(code[0]!));
    line = _hidePlaces(line, hide, show);
    line = line.replaceAllMapped(
      _hosts,
      (host) => _time.hasMatch(host[0]!) ? host[0]! : hide(_host),
    );
    return show(_hideFiles(line, show));
  }

  /// [line] with its private keyed values, URLs and paths hidden.
  String _hidePlaces(
    String line,
    String Function(String) hide,
    String Function(String) show,
  ) {
    final StringBuffer out = StringBuffer();
    int done = 0;
    int from = 0;
    while (true) {
      final RegExpMatch? match = _start
          .allMatches(line, from)
          .cast<RegExpMatch?>()
          .firstOrNull;
      if (match == null) break;
      from = match.end;

      final String? key = match.namedGroup("key");
      int start = match.start;
      if (key != null) {
        final Match? change = _change.matchAsPrefix(line, match.end);
        if (change != null || match.end == line.length) {
          from = change?.end ?? match.end;
          continue;
        }
        start = match.end;
        if (_quote.matchAsPrefix(line, start) != null) start++;
      } else if (match.namedGroup("slash") != null) {
        final int? pathStart = _pathStart(line, done, match);
        if (pathStart == null) continue;
        start = pathStart;
      }

      final int end = _valueEnd(line, start);
      final String value = show(line.substring(start, end));
      out
        ..write(line.substring(done, start))
        ..write(
          hide(
            key != null
                ? _whole(key, value)
                : match.namedGroup("url") != null
                ? _url
                : _path,
          ),
        );
      done = from = end;
    }
    out.write(line.substring(done));
    return "$out";
  }

  /// Where the path around [slash] starts, no earlier than [from], or `null`
  /// when the slash is not part of a path.
  static int? _pathStart(String line, int from, Match slash) {
    final bool opens =
        slash.start == from || _opening.hasMatch(line[slash.start - 1]);
    final bool closes = slash.end == line.length || line[slash.end] == " ";
    if (opens) return closes ? null : slash.start;

    int wordStart = slash.start;
    while (wordStart > from && !_opening.hasMatch(line[wordStart - 1])) {
      wordStart--;
    }
    final String word = _word.matchAsPrefix(line, wordStart)![0]!;
    if (_slashedWord.hasMatch(word.replaceFirst(_trailing, ""))) return null;
    return _nameStart(line, from, slash.start);
  }

  /// Where the private value that starts at [start] ends. A quoted one ends at
  /// a quote that something known follows, or else at the last on the line: a
  /// name may hold quotes itself.
  static int _valueEnd(String line, int start) {
    final String before = start == 0 ? "" : line[start - 1];
    if (_quote.hasMatch(before)) {
      final int known = line.indexOf(
        RegExp("$before(?=\\s*\$|$_endPattern)"),
        start,
      );
      if (known >= 0) return known;
      final int last = line.lastIndexOf(before);
      if (last >= start) return last;
    }
    final int end = line.indexOf(_end, start);
    if (end >= 0) return end;
    return before == "(" && line.endsWith(")") ? line.length - 1 : line.length;
  }

  /// [line] with the file names in it replaced by their numbers.
  String _hideFiles(String line, String Function(String) show) {
    final StringBuffer out = StringBuffer();
    int done = 0;
    for (final RegExpMatch extension in _fileEnd.allMatches(line)) {
      final int start = _nameStart(line, done, extension.start);
      if (start >= extension.start) continue;
      out
        ..write(line.substring(done, start))
        ..write(_file(show(line.substring(start, extension.end))));
      done = extension.end;
    }
    out.write(line.substring(done));
    return "$out";
  }

  /// Where a name that ends at [to] starts: after a quote, or at the first
  /// word from [from] that is not an ordinary one.
  static int _nameStart(String line, int from, int to) {
    for (final Match match in _word.allMatches(line.substring(from, to))) {
      final String word = match[0]!;
      final int bracket = _brackets.matchAsPrefix(word)?.end ?? 0;
      final int start = from + match.start + bracket;
      if (from + match.end == to) {
        final bool quoted =
            start < to && _quote.matchAsPrefix(line, start) != null;
        return quoted ? start + 1 : start;
      }
      final String bare = word.substring(bracket);
      if (_isOrdinary(bare, line.substring(from + match.end, to))) continue;
      return _quote.matchAsPrefix(bare) != null ? start + 1 : start;
    }
    return to;
  }

  /// Whether [word] belongs to the log line and not to the name after it. A
  /// capital starts most names, so a capitalized word counts only when [rest]
  /// goes on with an ordinary one.
  static bool _isOrdinary(String word, String rest) {
    if (_exceptionName.hasMatch(word)) return true;
    final String bare = word.replaceFirst(_trailing, "");
    if (bare.isEmpty || _ordinaryWords.contains(bare)) return true;
    if (bare.replaceAll(_marks, "").replaceAll(_quote, "").isEmpty) return true;
    if (!_ordinaryWords.contains(bare.toLowerCase())) return false;
    return word.endsWith(":") ||
        _ordinaryWords.contains(_word.firstMatch(rest)?[0]);
  }

  /// The placeholder for the file at [path]: its number and, when it is a
  /// known one, its extension.
  String _file(String path) {
    final String name = path.substring(path.lastIndexOf(RegExp(r"[\\/]")) + 1);
    final int number = _files.putIfAbsent(name, () => _files.length + 1);
    return "<file $number>${_lastExtension.firstMatch(name)?[0] ?? ""}";
  }

  /// The placeholder for [value], which [key] says is private.
  String _whole(String key, String value) {
    final String name = key.toLowerCase();
    bool isOne(List<String> kinds) =>
        kinds.any((kind) => name.endsWith(kind) || name.endsWith("${kind}s"));
    if (isOne(["host", "host lookup", "address", "server"])) return _host;
    if (value.contains("://") || isOne(["url", "uri", "link"])) return _url;
    if (isOne(["file"])) return _file(value);
    return isOne(_nameKeys) || isOne(_metadataKeys) ? _name : _path;
  }

  /// [input] with its keys and values made safe.
  Map<String, Object?> _map(Map<Object?, Object?> input) => {
    for (final MapEntry(:key, :value) in input.entries)
      text("$key"): switch ("$key") {
        "skin" || "script" => _named(value),
        final String name when _wholeKey.hasMatch(name) => _keyed(name, value),
        _ => _value(value),
      },
  };

  /// [value] made safe by what is in it.
  Object? _value(Object? value) => switch (value) {
    null || num() || bool() => value,
    Map<Object?, Object?>() => _map(value),
    Iterable<Object?>() => [for (final Object? item in value) _value(item)],
    _ => text("$value"),
  };

  /// [value] replaced whole, because of its [key].
  Object? _keyed(String key, Object? value) => switch (value) {
    null || num() || bool() => value,
    Iterable<Object?>() => [
      for (final Object? item in value) _keyed(key, item),
    ],
    _ => _whole(key, "$value"),
  };

  /// The name of a skin or script, without the folder it is in.
  Object? _named(Object? value) {
    if (value is! String) return _value(value);
    if (value.contains("://")) return text(value);
    final bool absolute = RegExp(
      r"^(?:[\\/~]|[A-Za-z]:[\\/])",
    ).hasMatch(value);
    return redact(
      absolute
          ? value.substring(value.lastIndexOf(RegExp(r"[\\/]")) + 1)
          : value,
    );
  }
}
