// Brings the pinned fallback fonts (packages/core/amped_fallback_fonts/lib/fonts.json)
// up to date, and fetches them. Run from the repository root:
//
//     dart run tool/dev/update_emoji_font.dart          # Noto Emoji, to the latest
//     dart run tool/dev/update_emoji_font.dart --all    # and every Noto Sans script
//     dart run tool/dev/update_emoji_font.dart --check  # only say whether it is stale
//
// Noto Emoji (the black and white one) comes from the Google Fonts repository,
// the Noto Sans scripts from the Noto project's. Each is pinned to the commit
// it was read at, with the file's SHA-256, so a build always gets the same
// bytes; this command is what moves the pin. The monthly "Fallback fonts"
// workflow runs it and opens a pull request when something changed.
//
// Set GITHUB_TOKEN to raise GitHub's rate limit.
import "dart:convert";
import "dart:io";

import "package:amped_font_builder/builder.dart";

const String manifestPath = "packages/core/amped_fallback_fonts/lib/fonts.json";

/// Files that come from the Google Fonts repository, by their pinned URLs.
const String googleFonts = "google/fonts";
const String notoFonts = "notofonts/notofonts.github.io";

Future<void> main(List<String> args) async {
  final all = args.contains("--all");
  final check = args.contains("--check");
  final file = File(manifestPath);
  if (!file.existsSync()) {
    stderr.writeln("Run this from the repository root.");
    exit(2);
  }
  final manifest = FontManifest.parse(file.readAsStringSync());

  final googleSha = await _latestCommit(googleFonts, "ofl/notoemoji");
  final notoSha = all ? await _latestCommit(notoFonts, "fonts") : null;

  final updated = <FontFile>[];
  var changed = false;
  for (final entry in manifest.files) {
    final fromGoogle = entry.url.contains("/google/fonts/");
    final fromNoto = entry.url.contains("/notofonts/notofonts.github.io/");
    final sha = fromGoogle ? googleSha : (all && fromNoto ? notoSha : null);
    if (sha == null) {
      updated.add(entry);
      continue;
    }
    final repo = fromGoogle ? googleFonts : notoFonts;
    final url = entry.url.replaceFirst(
      RegExp("/$repo/[^/]+/"),
      "/$repo/$sha/",
    );
    final bytes = await download(url);
    final digest = sha256Of(bytes);
    if (digest != entry.sha256 || url != entry.url) {
      changed = true;
      stdout.writeln(
        "${entry.file}: ${_short(entry.sha256)} -> ${_short(digest)}",
      );
    }
    updated.add(entry.copyWith(url: url, sha256: digest));
  }

  if (!changed) {
    stdout.writeln("The fallback fonts are up to date.");
    return;
  }
  if (check) {
    stdout.writeln("The fallback fonts are out of date.");
    exit(1);
  }
  file.writeAsStringSync(FontManifest(updated).encode());
  stdout.writeln(
    "Pinned. Run `dart run build_runner build --workspace` to fetch them.",
  );
}

String _short(String sha) => sha.isEmpty ? "(none)" : sha.substring(0, 8);

/// The latest commit that touched [path] of [repo].
Future<String> _latestCommit(String repo, String path) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        "https://api.github.com/repos/$repo/commits?path=$path&per_page=1",
      ),
    );
    request.headers.set("Accept", "application/vnd.github+json");
    final token = Platform.environment["GITHUB_TOKEN"];
    if (token != null && token.isNotEmpty) {
      request.headers.set("Authorization", "Bearer $token");
    }
    final response = await request.close();
    final body = await utf8.decodeStream(response);
    if (response.statusCode != 200) {
      throw StateError(
        "GitHub answered ${response.statusCode} for $repo: $body",
      );
    }
    return (jsonDecode(body) as List<Object?>)
            .cast<Map<String, Object?>>()
            .first["sha"]!
        as String;
  } finally {
    client.close();
  }
}
