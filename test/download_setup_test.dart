import "dart:convert";
import "dart:io";

import "package:amped/src/app/download_setup.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

/// Has lost every login.
class _NoLogins implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    "a failed download names its source on screen, not in the log",
    () async {
      final folder = Directory.systemTemp.createTempSync("download_setup");
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel("plugins.flutter.io/path_provider"),
            (call) async => folder.path,
          );
      final log = MemoryInterface(now: DateTime.now);
      await Arcane.logger.registerInterface(log);
      final store = MemoryKeyValueStore();
      await store.setString(
        "amped.library_sources",
        jsonEncode([
          {
            "id": "nas",
            "type": RemoteSourceType.navidrome.name,
            "name": "Dad's NAS",
            "server": "http://127.0.0.1:1",
            "user": "dad",
          },
        ]),
      );
      final sources = LibrarySourceManager(
        store: store,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: _NoLogins(),
      );
      await sources.restore();
      final downloads = setUpDownloads(sources, store);
      addTearDown(() async {
        Arcane.logger.reset();
        sources.dispose();
        downloads.dispose();
        await Injector.instance.reset();
        folder.deleteSync(recursive: true);
      });

      final location = SourceLocation.build("nas", "1");
      await downloads.enqueue([
        DownloadRequest(location: location, title: "Song", group: "nas"),
      ]);
      await pumpEventQueue(times: 100);

      final record = downloads.recordOf(location)!;
      expect(record.status, DownloadStatus.failed);
      expect(record.error, "No saved password for Dad's NAS.");
      expect(log.text, isNot(contains("Dad")));
      await expectLater(
        sources.resolve(location),
        throwsA(
          isA<SourceException>().having(
            (error) => "$error",
            "text",
            isNot(contains("Dad")),
          ),
        ),
      );
    },
  );
}
