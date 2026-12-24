/// The notes of one release: its version and their text.
typedef ReleaseNotes = ({String version, String notes});

/// A file of a release: an installer or package.
typedef UpdateAsset = ({String name, Uri url, int size, String sha256});

/// A release published in a release.json.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    this.buildNumber,
    this.notes = "",
    this.downloadUrl,
    this.history = const [],
    this.assets = const [],
  });

  /// `1.2.3`, without any `+build` part.
  final String version;

  /// The build number (`45` of `1.2.3+45`), when the release has one.
  final int? buildNumber;

  /// The release notes in Markdown; empty when the release has none.
  final String notes;

  /// Where the release can be downloaded, when the file says.
  final Uri? downloadUrl;

  /// The notes of releases published before this one (the file's
  /// `releases`), in the order it lists them. [since] narrows them to those a
  /// running app has missed.
  final List<ReleaseNotes> history;

  /// The release's files, as the file's `assets` lists them.
  final List<UpdateAsset> assets;

  /// What there is to read about this release: its own notes, then those of
  /// [history], newest first.
  List<ReleaseNotes> get releases => [
    (version: version, notes: notes),
    ...[
      for (final release in history)
        if (compareVersions(release.version, version) < 0) release,
    ]..sort((a, b) => compareVersions(b.version, a.version)),
  ];

  /// This release with only the history newer than [running], the version an
  /// app has now.
  UpdateInfo since(String running) => UpdateInfo(
    version: version,
    buildNumber: buildNumber,
    notes: notes,
    downloadUrl: downloadUrl,
    assets: assets,
    history: [
      for (final release in history)
        if (compareVersions(release.version, running) > 0) release,
    ],
  );

  /// The release in [json] for [platform] (`macos`, `windows`, `linux`,
  /// `android` or `ios`).
  ///
  /// [json] is either one release (`version`, `buildNumber`, and notes as
  /// `notes`, `releaseNotes`, a `data` list of `{type, message}` or
  /// `summary` with `sections`) or desktop_updater's app-archive.json, a
  /// list of `items` of which the newest stable one for [platform] counts.
  /// Null when there is no release in it.
  ///
  /// The notes come out filtered to [platform]: an entry tagged for other
  /// platforms is left out and the tags are stripped from the rest (see
  /// [_forPlatform]).
  static UpdateInfo? parse(Object? json, {required String platform}) {
    if (json is! Map) return null;
    final items = json["items"];
    if (items is List) {
      UpdateInfo? best;
      for (final item in items) {
        if (item is! Map) continue;
        if (item["platform"] != platform) continue;
        final channel = item["channel"];
        if (channel != null && channel != "stable") continue;
        final info = _release(item, platform);
        if (info != null && (best == null || info.isNewerThanInfo(best))) {
          best = info;
        }
      }
      return best;
    }
    return _release(json, platform);
  }

  static UpdateInfo? _release(Map json, String platform) {
    final raw = json["version"];
    if (raw is! String) return null;
    final plus = raw.indexOf("+");
    final version = (plus < 0 ? raw : raw.substring(0, plus)).trim();
    if (version.isEmpty) return null;
    final build =
        json["buildNumber"] ?? (plus < 0 ? null : raw.substring(plus + 1));
    // The site's release.json gives the release's page as `notes` and its
    // text as `body`.
    final page = json["notes"];
    final url =
        json["url"] ??
        json["downloadUrl"] ??
        (page is String && page.startsWith("http") ? page : null);
    return UpdateInfo(
      version: version,
      buildNumber: build is int ? build : int.tryParse("${build ?? ""}"),
      notes: _forPlatform(_notes(json), platform),
      downloadUrl: url is String ? Uri.tryParse(url) : null,
      history: _history(json["releases"], platform),
      assets: _assets(json["assets"]),
    );
  }

  /// The `{version, body}` maps of [releases]; anything else is left out.
  /// The bodies are filtered to [platform] as the release's own notes are.
  static List<ReleaseNotes> _history(Object? releases, String platform) => [
    if (releases is List)
      for (final release in releases)
        if (release case {
          "version": final String version,
          "body": final String body,
        })
          (
            version: version,
            notes: _forPlatform(body.replaceAll("\r\n", "\n").trim(), platform),
          ),
  ];

  /// The files of [assets] that can be checked once downloaded: those with
  /// a plain name, an HTTPS address, a size and a SHA-256 digest.
  static List<UpdateAsset> _assets(Object? assets) => [
    if (assets is List)
      for (final asset in assets)
        if (asset
            case {
              "name": final String name,
              "url": final String url,
              "size": final int size,
              "sha256": final String sha256,
            }
            when !name.contains("/") && !name.contains(r"\") && size > 0)
          if (Uri.tryParse(url) case final address?
              when address.isScheme("https") &&
                  _digest.hasMatch(sha256.toLowerCase()))
            (
              name: name,
              url: address,
              size: size,
              sha256: sha256.toLowerCase(),
            ),
  ];

  static final RegExp _digest = RegExp(r"^[0-9a-f]{64}$");

  /// The platform tags CHANGELOG.md knows, as the table at its top lists
  /// them. An entry whose tags are all known but none for the platform being
  /// filtered is the one left out of that platform's notes.
  static const Set<String> _knownTags = {
    "all",
    "mobile",
    "desktop",
    "web",
    "macos",
    "windows",
    "linux",
    "android",
    "ios",
  };

  /// A list entry that starts with platform tags: its indent, marker and the
  /// space after it, the run of tags, and the entry's text.
  static final RegExp _taggedEntry = RegExp(
    r"^(\s*(?:[-*+]|\d+\.)\s+)((?:\[[a-z]+\] )+)(.*)$",
  );

  /// One `[tag]` within a run of leading tags.
  static final RegExp _oneTag = RegExp(r"\[([a-z]+)\]");

  /// A changelog group heading under `## Unreleased`: `### [all]`,
  /// `### [macos]`, … — a heading whose text is only platform tags.
  static final RegExp _groupHeading = RegExp(
    r"^(#{1,6}) (\[[a-z]+\](?: \[[a-z]+\])*)$",
  );

  /// Whether what is tagged [tag] is for [platform] too.
  static bool _covers(String tag, String platform) =>
      tag == "all" ||
      tag == platform ||
      tag ==
          (platform == "android" || platform == "ios" ? "mobile" : "desktop");

  /// The [notes] with the entries of other platforms taken out: an entry's
  /// leading tags (`[desktop]`, `[macos]`, …) say which platforms it is for.
  /// `[all]` stays everywhere, `[desktop]` on computers, `[mobile]` on phones,
  /// a system's own tag there, and an entry whose tags are all known but none of these goes,
  /// with its indented continuation lines. The tags are stripped from the
  /// entries that stay. A group heading (`### [all]`, …) stays when the
  /// platform it names is one the notes keep, and goes with its group when
  /// none is. Lines without a known tag — other headings, paragraphs, the
  /// notes GitHub generates — stay as they are.
  static String _forPlatform(String notes, String platform) {
    final kept = StringBuffer();
    var dropping = false;
    for (final line in notes.split("\n")) {
      final entry = _taggedEntry.firstMatch(line);
      if (entry != null) {
        final tags = entry.group(2)!;
        final names = [
          for (final tag in _oneTag.allMatches(tags)) tag.group(1)!,
        ];
        // A `[word]` the app does not know is not a platform tag: the entry
        // stays, tags and all, rather than risk dropping real content.
        final known = names.every(_knownTags.contains);
        dropping = known && !names.any((name) => _covers(name, platform));
        if (dropping) continue;
        // The tags go from the entries that stay; an entry with a tag the
        // app does not know stays as it is, tags and all.
        kept.writeln(known ? "${entry.group(1)}${entry.group(3)}" : line);
        continue;
      }
      // A group heading goes with the entries of its platform: it stays
      // when the platform is one the notes keep, and when it goes, the
      // blank line after it goes too, as under a dropped entry.
      final heading = _groupHeading.firstMatch(line);
      if (heading != null) {
        final names = [
          for (final tag in _oneTag.allMatches(heading.group(2)!))
            tag.group(1)!,
        ];
        final known = names.every(_knownTags.contains);
        dropping = known && !names.any((name) => _covers(name, platform));
        if (dropping) continue;
        kept.writeln(line);
        continue;
      }
      final blank = line.trim().isEmpty;
      final indented = line.startsWith(" ") || line.startsWith("\t");
      // The lines of an entry being dropped: its continuation lines and the
      // blank line after it.
      if (dropping && (blank || indented)) continue;
      dropping = false;
      kept.writeln(line);
    }
    return kept.toString().trim();
  }

  static String _notes(Map json) {
    for (final key in const ["body", "notes", "releaseNotes", "changes"]) {
      final value = json[key];
      if (value is String) {
        // A link to the release's page is not its notes.
        if (key == "notes" && value.startsWith("http")) continue;
        return value.trim();
      }
      if (value is List) return _lines(value);
    }
    final data = json["data"];
    if (data is List) return _lines(data);
    final buffer = StringBuffer();
    final summary = json["summary"];
    if (summary is String) buffer.writeln(summary.trim());
    final sections = json["sections"];
    if (sections is List) {
      for (final section in sections) {
        if (section is! Map) continue;
        final title = section["title"];
        if (title is String) buffer.writeln("\n$title");
        final items = section["items"];
        if (items is List) buffer.writeln(_lines(items));
      }
    }
    return buffer.toString().trim();
  }

  /// A list of strings, `{message}` or `{body}` maps as a Markdown list.
  static String _lines(List items) => [
    for (final item in items)
      if (item is String)
        "- $item"
      else if (item is Map && (item["message"] ?? item["body"]) is String)
        "- ${item["message"] ?? item["body"]}",
  ].join("\n");

  /// Whether this release is newer than the one running: by build number
  /// when both have one, else by version.
  bool isNewerThan(String version, {int? build}) {
    final mine = buildNumber;
    if (mine != null && build != null && mine != build) return mine > build;
    return compareVersions(this.version, version) > 0;
  }

  /// Whether this release is newer than [other].
  bool isNewerThanInfo(UpdateInfo other) =>
      isNewerThan(other.version, build: other.buildNumber);

  /// Orders versions by their numeric parts (`1.10.0` after `1.9.0`); a
  /// part that is not a number counts as 0, and a pre-release suffix
  /// (`1.2.0-beta`) as before its release.
  static int compareVersions(String a, String b) {
    final left = _parts(a);
    final right = _parts(b);
    for (var i = 0; i < 3; i++) {
      final c = left.numbers[i].compareTo(right.numbers[i]);
      if (c != 0) return c;
    }
    if (left.pre == right.pre) return 0;
    if (left.pre) return -1;
    return 1;
  }

  static ({List<int> numbers, bool pre}) _parts(String version) {
    final core = version.split("+").first;
    final dash = core.indexOf("-");
    final numbers = (dash < 0 ? core : core.substring(0, dash))
        .split(".")
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList();
    while (numbers.length < 3) {
      numbers.add(0);
    }
    return (numbers: numbers, pre: dash >= 0);
  }
}
