import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:flutter_test/flutter_test.dart";

class _Secrets implements SecureStore {
  final Map<String, String> values = {};
  bool broken = false;

  Result<T, AppError> _answer<T>(T Function() use) =>
      broken ? const Result.error(UnexpectedError("locked")) : Result.ok(use());

  @override
  FutureResult<String?, AppError> read(String key) async =>
      _answer(() => values[key]);

  @override
  FutureResult<void, AppError> write(String key, String value) async =>
      _answer(() => values[key] = value);

  @override
  FutureResult<void, AppError> delete(String key) async =>
      _answer(() => values.remove(key));
}

void main() {
  group("SecureCredentialStore", () {
    test("keeps a login per server", () async {
      final secrets = _Secrets();
      final store = SecureCredentialStore(storage: secrets);
      expect(await store.read("smb://nas"), isNull);
      await store.write("smb://nas", const RemoteLogin("ann", "pw"));
      expect(await store.read("smb://nas"), const RemoteLogin("ann", "pw"));
      expect(await store.read("smb://other"), isNull);
      await store.delete("smb://nas");
      expect(await store.read("smb://nas"), isNull);
    });

    test("a damaged login counts as none", () async {
      final secrets = _Secrets();
      final store = SecureCredentialStore(storage: secrets);
      secrets.values["amped.remote.smb://nas"] = "not json";
      expect(await store.read("smb://nas"), isNull);
    });

    test("a failed read keeps the saved login", () async {
      final secrets = _Secrets();
      final store = SecureCredentialStore(storage: secrets);
      await store.write("smb://nas", const RemoteLogin("ann", "pw"));
      final unavailable = throwsA(
        isA<SourceException>().having(
          (e) => e.failure.problem,
          "problem",
          SourceProblem.passwordStoreUnavailable,
        ),
      );

      secrets.broken = true;
      await expectLater(store.read("smb://nas"), unavailable);
      await expectLater(
        store.write("smb://nas", const RemoteLogin("a", "b")),
        unavailable,
      );
      await store.delete("smb://nas");

      secrets.broken = false;
      expect(await store.read("smb://nas"), const RemoteLogin("ann", "pw"));
    });

    test("the log does not quote a damaged login", () async {
      Arcane.logger.reset();
      final log = MemoryInterface(now: DateTime.now);
      await Arcane.logger.registerInterface(log);
      addTearDown(Arcane.logger.reset);
      final secrets = _Secrets();
      secrets.values["amped.remote.smb://nas"] =
          '{"user":"ann","password":"correct horse, battery"';
      final store = SecureCredentialStore(storage: secrets);
      expect(await store.read("smb://nas"), isNull);
      expect(log.text, contains("Could not read the saved login"));
      expect(log.text, contains("FormatException"));
      expect(log.text, isNot(contains("horse")));
      expect(log.text, isNot(contains("ann")));
    });

    test("a login compares by value", () {
      expect(const RemoteLogin("a", "b"), const RemoteLogin("a", "b"));
      expect(
        const RemoteLogin("a", "b").hashCode,
        const RemoteLogin("a", "b").hashCode,
      );
      expect(const RemoteLogin("a", "b"), isNot(const RemoteLogin("a", "c")));
      const request = RemoteLoginRequest("smb://nas", error: "no");
      expect(request.error, "no");
    });
  });

  group("RemoteSourceType", () {
    test("every kind has a title and a description", () {
      final l = lookupAppLocalizations(const Locale("en"));
      for (final type in RemoteSourceType.values) {
        expect(type.title(l), isNotEmpty);
        expect(type.description(l), isNotEmpty);
        expect(type.description(l, handheld: true), isNotEmpty);
      }
      expect(RemoteSourceType.plex.title(l), "Plex");
      expect(
        RemoteSourceType.plex.description(l, handheld: true),
        isNot(RemoteSourceType.plex.description(l)),
      );
    });
  });

  group("SourceSettings", () {
    test("episodes count as played by share or by time left", () {
      const percent = PodcastCompletion();
      expect(
        percent.isCompleted(
          position: const Duration(seconds: 90),
          duration: const Duration(seconds: 100),
        ),
        isTrue,
      );
      expect(
        percent.isCompleted(
          position: const Duration(seconds: 50),
          duration: const Duration(seconds: 100),
        ),
        isFalse,
      );
      const remaining = PodcastCompletion(mode: CompletionMode.remaining);
      expect(
        remaining.isCompleted(
          position: const Duration(seconds: 50),
          duration: const Duration(seconds: 100),
        ),
        isTrue,
      );
      expect(
        remaining.isCompleted(
          position: const Duration(seconds: 10),
          duration: const Duration(minutes: 10),
        ),
        isFalse,
      );
      expect(percent.isCompletedAt(1, null), isTrue);
      expect(percent.isCompletedAt(0.8, null), isFalse);
      expect(percent.isCompletedAt(0.95, null), isTrue);
      expect(remaining.isCompletedAt(0.5, null), isFalse);
      expect(
        remaining.isCompletedAt(0.99, const Duration(minutes: 10)),
        isTrue,
      );
      expect(
        remaining.isCompletedAt(0.5, const Duration(minutes: 10)),
        isFalse,
      );
    });

    test("completion survives JSON and repairs odd values", () {
      const completion = PodcastCompletion(
        mode: CompletionMode.remaining,
        percent: 80,
        remaining: Duration(minutes: 2),
      );
      expect(PodcastCompletion.fromJson(completion.toJson()), completion);
      expect(PodcastCompletion.fromJson(null), const PodcastCompletion());
      final odd = PodcastCompletion.fromJson({
        "mode": "nonsense",
        "percent": 10,
        "remainingSeconds": -5,
      });
      expect(odd.mode, CompletionMode.percent);
      expect(odd.percent, PodcastCompletion.minPercent);
      expect(odd.remaining, const PodcastCompletion().remaining);
      final bad = PodcastCompletion.fromJson({"percent": "x"});
      expect(bad.percent, const PodcastCompletion().percent);
      final changed = completion.copyWith(
        mode: CompletionMode.percent,
        percent: 95,
        remaining: const Duration(seconds: 10),
      );
      expect(
        [changed.mode, changed.percent, changed.remaining],
        [
          CompletionMode.percent,
          95,
          const Duration(seconds: 10),
        ],
      );
      expect(changed.hashCode, isNot(completion.hashCode));
      expect(completion.copyWith(), completion);
    });

    test("settings survive JSON, older forms and bad values", () {
      const usual = SourceSettings();
      expect(SourceSettings.usualFor(podcast: true), usual);
      expect(SourceSettings.usualFor(podcast: false).refreshes, isFalse);
      expect(usual.refreshes, isTrue);
      final custom = usual.copyWith(
        refreshAtStartup: false,
        refreshWhileRunning: false,
        refreshInBackground: true,
        refreshEvery: const Duration(hours: 1),
        refreshFirst: const Duration(minutes: 1),
        completion: const PodcastCompletion(percent: 100),
      );
      expect(SourceSettings.fromJson(custom.toJson(), usual), custom);
      expect(
        custom.hashCode,
        SourceSettings.fromJson(custom.toJson(), usual).hashCode,
      );
      expect(SourceSettings.fromJson(null, usual), same(usual));
      expect(usual.copyWith(), usual);

      final old = SourceSettings.fromJson({"refresh": false}, usual);
      expect(old.refreshAtStartup, isFalse);
      expect(old.refreshWhileRunning, isFalse);
      final zero = SourceSettings.fromJson({
        "refreshMinutes": 0,
        "refreshFirstSeconds": -1,
      }, usual);
      expect(zero.refreshEvery, usual.refreshEvery);
      expect(zero.refreshFirst, usual.refreshFirst);
    });
  });

  group("WebDavFileSystem", () {
    late HttpServer server;
    late int status;
    var requests = <String>[];

    setUp(() async {
      status = 207;
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        requests.add("${request.method} ${request.uri.path}");
        final response = request.response..statusCode = status;
        if (request.method == "PROPFIND" && status == 207) {
          response.write(
            '<?xml version="1.0"?><D:multistatus xmlns:D="DAV:"> '
            "<D:response><D:propstat/></D:response>"
            "<D:response><D:href>/dav/</D:href></D:response>"
            "<D:response><D:href>/dav/song.mp3</D:href></D:response>"
            "<D:response><D:href>/dav/Folder</D:href><D:propstat><D:prop>"
            "<D:resourcetype><D:collection/></D:resourcetype></D:prop>"
            "</D:propstat></D:response></D:multistatus>",
          );
        } else if (status == 206) {
          response.write("bc");
        } else if (status == 200 && request.method == "GET") {
          response.write("abcdef");
        }
        await response.close();
      });
    });
    tearDown(() => server.close(force: true));

    RemoteLocation where() => RemoteLocation.tryParse(
      "webdav://u:p@127.0.0.1:${server.port}/dav/",
    )!;

    test("connect checks the folder and keeps the login", () async {
      final system = await WebDavFileSystem.connect(where());
      expect(requests, ["PROPFIND /dav/"]);
      final entries = await system.list("/dav/");
      expect(
        entries.map((e) => e.name),
        unorderedEquals(["song.mp3", "Folder"]),
      );
      await system.close();
    });

    test(
      "connect fails for a refused login or an unreachable server",
      () async {
        status = 401;
        await expectLater(
          WebDavFileSystem.connect(where()),
          throwsA(isA<RemoteAuthException>()),
        );
        status = 403;
        await expectLater(
          WebDavFileSystem.connect(where()),
          throwsA(isA<RemoteAuthException>()),
        );
        final dead = where();
        await server.close(force: true);
        await expectLater(
          WebDavFileSystem.connect(dead),
          throwsA(isA<Object>()),
        );
        server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      },
    );

    test("other statuses are errors", () async {
      final system = WebDavFileSystem(where());
      status = 500;
      await expectLater(system.list("/dav/"), throwsA(isA<HttpException>()));
      status = 404;
      await expectLater(system.size("/dav/x"), throwsA(isA<HttpException>()));
      await expectLater(
        system.download("/dav/x", File("${Directory.systemTemp.path}/nope")),
        throwsA(isA<HttpException>()),
      );
      await expectLater(
        system.openRead("/dav/x", 0).toList(),
        throwsA(isA<HttpException>()),
      );
      status = 401;
      await expectLater(
        system.size("/dav/x"),
        throwsA(isA<RemoteAuthException>()),
      );
      await expectLater(
        system.download("/dav/x", File("${Directory.systemTemp.path}/nope")),
        throwsA(isA<RemoteAuthException>()),
      );
      await expectLater(
        system.openRead("/dav/x", 0).toList(),
        throwsA(isA<RemoteAuthException>()),
      );
      await system.close();
    });

    test("a ranged answer is passed on, a whole one trimmed", () async {
      final system = WebDavFileSystem(where());
      status = 206;
      expect(
        utf8.decode([
          for (final c in await system.openRead("/dav/x", 1, 3).toList()) ...c,
        ]),
        "bc",
      );
      status = 200;
      expect(
        utf8.decode([
          for (final c in await system.openRead("/dav/x", 2).toList()) ...c,
        ]),
        "cdef",
      );
      expect(
        utf8.decode([
          for (final c in await system.openRead("/dav/x", 0, 2).toList()) ...c,
        ]),
        "ab",
      );
      final progress = <int>[];
      final dir = Directory.systemTemp.createTempSync("amped_dav");
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File("${dir.path}/x");
      await system.download(
        "/dav/x",
        file,
        onProgress: (received, total) => progress.add(received),
      );
      expect(file.readAsStringSync(), "abcdef");
      expect(progress.last, 6);
      await system.close();
    });
  });
}
