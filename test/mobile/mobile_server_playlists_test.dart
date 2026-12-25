import "dart:convert";
import "dart:io";

import "package:amped/src/mobile/mobile_playlists_page.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "mobile_harness.dart";

/// A Plex server with one song, in the playlist "Road".
Future<HttpServer> _plex() async {
  final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  const song = {
    "ratingKey": "1",
    "title": "Song",
    "grandparentTitle": "Alpha",
    "Media": [
      {
        "Part": [
          {"key": "/library/parts/1/1/file.mp3"},
        ],
      },
    ],
  };
  http.listen((request) {
    final body = switch (request.uri.path) {
      "/library/sections" => {
        "Directory": [
          {"key": "2", "type": "artist"},
        ],
      },
      "/playlists" => {
        "Metadata": [
          {"ratingKey": "90", "title": "Road"},
        ],
      },
      _ => {
        "Metadata": [song],
      },
    };
    request.response
      ..write(jsonEncode({"MediaContainer": body}))
      ..close();
  });
  return http;
}

void main() {
  testWidgets("a server's playlist is listed, and can be copied", (
    tester,
  ) async {
    final secrets = <String, String>{};
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel("plugins.it_nomads.com/flutter_secure_storage"),
      (call) async {
        final arguments = call.arguments as Map;
        final key = arguments["key"] as String?;
        if (call.method == "write") {
          secrets[key!] = arguments["value"] as String;
        }
        return call.method == "read" ? secrets[key] : null;
      },
    );
    final h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    HttpOverrides.global = null;
    final server = (await tester.runAsync(_plex))!;
    addTearDown(() => tester.runAsync(() => server.close(force: true)));
    await tester.runAsync(() async {
      final config = await h.shell.sources.addPlex(
        name: "Plex",
        server: "http://127.0.0.1:${server.port}",
        token: "t",
      );
      await h.shell.sources.open(config.id);
    });

    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await tester.pumpWidget(h.app(MobilePlaylistsPage(shell: h.shell)));
    await settle();
    expect(find.text("Road"), findsOneWidget);

    await tester.tap(find.byTooltip("Show menu"));
    await settle();
    await tester.tap(find.text("Save a copy"));
    await settle();
    // The name offered is the playlist's own.
    await tester.tap(find.text(h.shell.localizations.ok));
    await settle();
    final copy = h.shell.savedPlaylists.playlists.single;
    expect(copy.name, "Road");
    expect(copy.items.single.title, "Alpha - Song");
  });
}
