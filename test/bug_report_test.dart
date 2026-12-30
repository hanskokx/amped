import "dart:io";

import "package:amped/src/dialogs/bug_report.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:url_launcher_platform_interface/link.dart";
import "package:url_launcher_platform_interface/url_launcher_platform_interface.dart";

void main() {
  const environment = "- Amped: 0.1.1 (1) abc1234\n- System: Test OS";

  test("a new issue carries the environment and the log", () {
    final uri = BugReport.newIssue(
      environment: environment,
      logs: "line one\nline two\n",
    );
    expect(uri.host, "github.com");
    expect(uri.path, "/hanskokx/amped/issues/new");
    expect(uri.queryParameters["labels"], "bug");
    final body = uri.queryParameters["body"]!;
    expect(body, contains("Amped: 0.1.1 (1) abc1234"));
    expect(body, contains("line one\nline two\n"));
  });

  test("a long log is cut from the start to fit the address", () {
    final logs = [
      for (var i = 0; i < 2000; i++) "2026-11-25 line number $i of the log",
    ].join("\n");
    final uri = BugReport.newIssue(environment: environment, logs: logs);
    expect(uri.toString().length, lessThanOrEqualTo(BugReport.maxUrlLength));
    final body = uri.queryParameters["body"]!;
    expect(body, contains("line number 1999 of the log"));
    expect(body, isNot(contains("line number 0 of the log")));
    expect(body, contains("the log is on the clipboard"));
  });

  test("a line that is cut does not start in the middle of a character", () {
    for (final start in ["", "x"]) {
      final uri = BugReport.newIssue(
        environment: environment,
        logs: "$start${"🎵" * 9000}",
      );
      expect(uri.toString().length, lessThanOrEqualTo(BugReport.maxUrlLength));
      final body = uri.queryParameters["body"]!;
      expect(body, contains("🎵"));
      expect(body, isNot(contains("\uFFFD")));
    }
  });

  test("a broken skin's report names it and asks what is wrong", () {
    final uri = BugReport.newIssue(
      environment: environment,
      logs: "Could not load the skin\n",
      skin: (name: "Alpha", link: Uri.parse("https://archive.org/details/a")),
    );
    expect(uri.queryParameters["title"], "Broken skin: Alpha");
    final body = uri.queryParameters["body"]!;
    expect(body, contains("Link: https://archive.org/details/a"));
    expect(body, contains("What is wrong with it?"));
    expect(body, contains("Could not load the skin"));
  });

  test("an empty log is still a report", () {
    final uri = BugReport.newIssue(environment: environment, logs: "");
    expect(uri.queryParameters["body"], contains("(empty)"));
  });

  test("the environment names the version, build and commit", () {
    final text = BugReport.environment(
      version: "0.1.1",
      buildNumber: "1",
      commit: "abc1234",
      operatingSystem: "Linux 6.8",
      locale: "en-US",
    );
    expect(text, contains("0.1.1 (1) abc1234"));
    expect(text, contains("Linux 6.8"));
    expect(text, contains("en-US"));
  });

  group("reporting from the app", () {
    late _Launcher launcher;
    late String clipboard;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final original = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = launcher = _Launcher();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == "Clipboard.setData") {
                clipboard = (call.arguments as Map)["text"] as String;
              }
              return null;
            });
      PackageInfo.setMockInitialValues(
        appName: "Amped",
        packageName: "a",
        version: "1.2.3",
        buildNumber: "4",
        buildSignature: "",
      );
      AppLogging.recent.clear();
      Arcane.logger.reset();
      await Arcane.logger.registerInterface(AppLogging.recent);
      addTearDown(() {
        UrlLauncherPlatform.instance = original;
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        Arcane.logger.reset();
        AppLogging.recent.clear();
      });
    });

    test("the log goes out without what is private in it", () async {
      Arcane.log("Could not open", metadata: {"path": "/Users/annabel/Séance"});
      expect(await BugReport.openForApp(locale: "en-US"), isTrue);
      final body = launcher.opened!.queryParameters["body"]!;
      for (final text in [clipboard, body]) {
        expect(text, contains("Amped: 1.2.3 (4)"));
        expect(text, contains("Could not open path=<path>"));
        expect(text, isNot(contains("annabel")));
      }
      expect("Amped: 1.2.3".allMatches(body), hasLength(1));
    });

    test("the run before is in it, marked", () async {
      final folder = Directory.systemTemp.createTempSync("amped_report");
      addTearDown(() => folder.deleteSync(recursive: true));
      Arcane.log("The last words");
      await AppLogging.openFile(folder, writer: "app");
      AppLogging.recent.clear();
      await AppLogging.openFile(folder, writer: "app");

      await BugReport.openForApp(locale: "en-US");
      expect(
        clipboard,
        matches(
          RegExp("did not end cleanly.*The last words.*This run", dotAll: true),
        ),
      );
    });

    test("a skin without a link has none in the log", () async {
      await BugReport.openForApp(
        locale: "en-US",
        skin: (name: "Alpha", link: null),
      );
      expect(AppLogging.recent.entries.single.metadata["link"], isNull);
    });

    test("a skin's name is in the log, its link only in the form", () async {
      await BugReport.openForApp(
        locale: "en-US",
        skin: (name: "Alpha", link: Uri.parse("https://archive.org/details/a")),
      );
      expect(clipboard, contains("skin=Alpha link=<url>"));
      expect(clipboard, isNot(contains("archive.org")));
      expect(
        launcher.opened!.queryParameters["body"],
        contains("Link: https://archive.org/details/a"),
      );
    });
  });
}

/// Notes the page that was opened.
class _Launcher extends UrlLauncherPlatform {
  Uri? opened;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened = Uri.parse(url);
    return true;
  }
}
