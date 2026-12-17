import "dart:io";

import "media_files.dart";

/// One entry of a playlist file: its location and, when the file records
/// them, its title and length.
class ListItem {
  const ListItem(this.location, {this.title, this.duration});

  final String location;
  final String? title;
  final Duration? duration;
}

/// Reading playlist files (`.m3u`, `.m3u8` and `.pls`).
abstract final class ListFiles {
  /// The entries of the `.m3u`/`.m3u8`/`.pls` file at [path], with the
  /// titles and lengths it records (`#EXTINF:length,title`;
  /// `TitleN=`/`LengthN=`). Relative paths resolve against the list's
  /// folder; a negative length means unknown.
  ///
  /// With [resolve], the locations that aren't URLs go through it instead
  /// (a list fetched from a network share resolves against the share).
  static Future<List<ListItem>> read(
    String path, {
    String Function(String location)? resolve,
  }) async {
    String text;
    try {
      text = await File(path).readAsString();
    } on Object {
      return const [];
    }
    return parse(
      text,
      isPls: MediaFiles.extensionOf(path) == "pls",
      folder: File(path).parent.path,
      resolve: resolve,
    );
  }

  /// The entries listed in [text], the contents of a `.pls` file when
  /// [isPls] is true and of an `.m3u`/`.m3u8` file otherwise. Relative
  /// locations resolve against [folder]; without one they stay as written.
  /// With [resolve], the locations that aren't URLs go through it instead.
  static List<ListItem> parse(
    String text, {
    required bool isPls,
    String? folder,
    String Function(String location)? resolve,
  }) {
    if (text.startsWith("\uFEFF")) text = text.substring(1);
    String resolveLocation(String location) {
      if (location.contains("://")) return location;
      if (resolve != null) return resolve(location);
      if (location.startsWith("/")) return location;
      if (folder == null) return location;
      return "$folder${Platform.pathSeparator}$location";
    }

    Duration? length(String? seconds) {
      final value = int.tryParse(seconds?.trim() ?? "");
      return value == null || value < 0 ? null : Duration(seconds: value);
    }

    final lines = text.split(RegExp(r"\r?\n")).map((l) => l.trim());
    if (isPls) {
      final fields = <String, Map<String, String>>{};
      final order = <String>[];
      for (final line in lines) {
        final match = RegExp(
          r"^(File|Title|Length)(\d+)=(.*)$",
          caseSensitive: false,
        ).firstMatch(line);
        if (match == null) continue;
        final number = match.group(2)!;
        if (!fields.containsKey(number)) order.add(number);
        (fields[number] ??= {})[match.group(1)!.toLowerCase()] = match.group(
          3,
        )!;
      }
      return [
        for (final number in order)
          if (fields[number]!["file"] case final file?)
            ListItem(
              resolveLocation(file),
              title: fields[number]!["title"],
              duration: length(fields[number]!["length"]),
            ),
      ];
    }
    final items = <ListItem>[];
    String? title;
    Duration? duration;
    for (final line in lines) {
      if (line.isEmpty) continue;
      if (line.toUpperCase().startsWith("#EXTINF:")) {
        final info = line.substring(8);
        final comma = info.indexOf(",");
        duration = length(comma < 0 ? info : info.substring(0, comma));
        title = comma < 0 ? null : info.substring(comma + 1);
        continue;
      }
      if (line.startsWith("#")) continue;
      items.add(
        ListItem(resolveLocation(line), title: title, duration: duration),
      );
      title = null;
      duration = null;
    }
    return items;
  }
}
