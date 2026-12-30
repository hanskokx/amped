import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:url_launcher/url_launcher.dart";

/// The skin a report is about, with the page it was downloaded from.
typedef SkinReport = ({String name, Uri? link});

/// A bug report for the issue tracker: a new issue with the environment and
/// the tail of the log filled in, and the report on the clipboard. The page is
/// only opened; the report is posted when the user submits it there.
abstract final class BugReport {
  /// The short git commit the build was made from, passed at build time with
  /// `--dart-define=AMPED_GIT_COMMIT=$(git rev-parse --short HEAD)`.
  static const String gitCommit = String.fromEnvironment("AMPED_GIT_COMMIT");

  /// Amped's own site.
  static const String website = "https://www.amped-player.com/";

  /// Where issues are listed.
  static const String issues = "https://github.com/hanskokx/amped/issues";

  /// The longest address the issue form takes (GitHub refuses about 8,000
  /// characters).
  static const int maxUrlLength = 7000;

  static const String _whatHappened =
      "**What happened?**\n\n"
      "<!-- Describe the problem and how to reproduce it. -->\n\n";

  static String _whatIsBroken(SkinReport skin) =>
      "**Skin**\n- Name: ${skin.name}\n"
      "- Link: ${skin.link ?? "not downloaded from the skin browser"}\n\n"
      "**What is wrong with it?**\n\n"
      "<!-- What looks or behaves wrong, and anything else that helps. -->\n\n";

  /// What the report says about the machine and the build.
  static String environment({
    required String version,
    required String buildNumber,
    String commit = "",
    String? operatingSystem,
    String? locale,
  }) {
    final os =
        operatingSystem ??
        "${Platform.operatingSystem} ${Platform.operatingSystemVersion}";
    return [
      "- Amped: $version ($buildNumber)${commit.isEmpty ? "" : " $commit"}",
      "- System: $os",
      if (locale != null) "- Language: $locale",
    ].join("\n");
  }

  /// The address of a new issue for [environment] and [logs]. [logs] is cut
  /// from the start to fit the address, keeping the latest lines.
  static Uri newIssue({
    required String environment,
    required String logs,
    SkinReport? skin,
  }) {
    const cut = "[earlier lines cut; the log is on the clipboard]\n";
    Uri build(String log) => Uri.parse(issues).replace(
      path: "/hanskokx/amped/issues/new",
      queryParameters: {
        "labels": "bug",
        "title": skin == null ? "Bug: " : "Broken skin: ${skin.name}",
        "body":
            "${skin == null ? _whatHappened : _whatIsBroken(skin)}"
            "**Environment**\n$environment\n\n"
            "<details>\n<summary>Log</summary>\n\n"
            "```\n$log```\n\n</details>\n",
      },
    );

    var log = logs.isEmpty
        ? "(empty)\n"
        : (logs.endsWith("\n") ? logs : "$logs\n");
    var uri = build(log);
    var trimmed = false;
    while (uri.toString().length > maxUrlLength && log.length > 1) {
      // Drop the oldest lines, a fifth at a time.
      var from = (log.length * 0.2).ceil();
      // Not in the middle of a character, such as an emoji, that takes two.
      if (log.codeUnitAt(from) & 0xFC00 == 0xDC00) from++;
      final next = log.indexOf("\n", from);
      log = next < 0 || next + 1 >= log.length
          ? log.substring(from)
          : log.substring(next + 1);
      trimmed = true;
      uri = build("$cut$log");
    }
    return trimmed ? uri : build(log);
  }

  /// Puts [report], which `LogReport` built, on the clipboard and opens the
  /// issue page with [environment] and the end of the report's log filled in.
  /// The link of [skin] is in the page only, where the user sees it before
  /// submitting. Returns whether the page opened.
  static Future<bool> open({
    required String environment,
    required String report,
    SkinReport? skin,
  }) async {
    await Clipboard.setData(ClipboardData(text: report));
    return launchUrl(
      newIssue(
        environment: environment,
        logs: LogReport.logOf(report),
        skin: skin,
      ),
      mode: LaunchMode.externalApplication,
    );
  }

  /// Opens the issue page for this build with the latest log lines filled
  /// in, as [open] does. [locale] is the language tag the app shows.
  /// Returns whether the page opened.
  static Future<bool> openForApp({
    required String locale,
    SkinReport? skin,
  }) async {
    if (skin != null) {
      Arcane.log(
        "Broken skin reported",
        metadata: {"skin": skin.name, "link": skin.link?.toString()},
        level: Level.info,
        module: "BugReport",
      );
    }
    final info = await PackageInfo.fromPlatform();
    final about = environment(
      version: info.version,
      buildNumber: info.buildNumber,
      commit: gitCommit,
      locale: locale,
    );
    return open(
      environment: about,
      report: LogReport.build(
        environment: about,
        current: AppLogging.recent.entries,
      ),
      skin: skin,
    );
  }
}
