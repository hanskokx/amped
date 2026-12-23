import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/screens/share_setup_page.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

/// A share kept in memory: what each folder holds.
class _FakeShare implements RemoteFileSystem {
  final Map<String, List<RemoteEntry>> tree = {
    "/": [const RemoteEntry("Music", isDirectory: true)],
    "/Music": [const RemoteEntry("Albums", isDirectory: true)],
    "/Music/Albums": [const RemoteEntry("a.mp3", isDirectory: false)],
  };

  /// Listing waits for this.
  Future<void>? gate;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    await gate;
    final entries = tree[path];
    if (entries == null) {
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    }
    return entries;
  }

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final l = lookupRemoteSourcesLocalizations(const Locale("en"));
  late _FakeShare share;
  Object? unreachable;
  var backs = 0;

  setUp(() {
    newManager();
    share = _FakeShare();
    unreachable = null;
    backs = 0;
    done = 0;
  });

  ShareProbe probe() {
    Future<RemoteFileSystem> connect(RemoteLocation location) async => share;
    return ShareProbe(
      factories: {RemoteScheme.smb: connect, RemoteScheme.webdav: connect},
      open: (host, port, timeout) async {
        // What is thrown is whatever the test says.
        // ignore: only_throw_errors
        if (unreachable case final error?) throw error;
      },
    );
  }

  Future<void> show(
    WidgetTester tester,
    RemoteSourceType type, {
    RemoteSourceConfig? editing,
    bool showBack = true,
    Size size = const Size(900, 1600),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        ShareSetupPage(
          sources: manager,
          type: type,
          editing: editing,
          showBack: showBack,
          probe: probe(),
          onBack: () => backs++,
          onDone: () => done++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey("share-$key"));

  Future<void> fill(WidgetTester tester, String key, String text) async {
    await tester.enterText(field(key), text);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) => tap(tester, field("next"));

  Future<void> toFinish(WidgetTester tester, {String host = "nas"}) async {
    await fill(tester, "address", host);
    await next(tester);
    await next(tester);
    await tap(tester, find.widgetWithText(ListTile, "Music"));
    await tap(tester, find.widgetWithText(ListTile, "Albums"));
    await next(tester);
    expect(find.text(l.shareStep(4, l.shareStepFinish)), findsOneWidget);
  }

  for (final (type, url) in [
    (RemoteSourceType.smb, "smb://nas/Music/Albums"),
    (RemoteSourceType.webdav, "webdavs://nas/Music/Albums"),
  ]) {
    testWidgets("a ${type.name} share is added in four steps", (tester) async {
      await show(tester, type);
      await toFinish(tester);
      expect(find.text(l.shareFound), findsOneWidget);
      await next(tester);
      expect(done, 1);
      expect(manager.remotes.single.type, type);
      expect(manager.remotes.single.server, url);
      expect(manager.remotes.single.name, "Albums");
    });
  }

  testWidgets("a failing server test says why and stays", (tester) async {
    unreachable = const SocketException("Connection refused");
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    expect(find.text(l.shareProblemUnreachable), findsOneWidget);
    expect(find.textContaining("Connection refused"), findsOneWidget);
    expect(find.text(l.shareStep(1, l.shareStepServer)), findsOneWidget);
  });

  testWidgets("Next never does nothing silently", (tester) async {
    await show(tester, RemoteSourceType.webdav);
    await next(tester);
    expect(find.text(l.shareNoHost), findsOneWidget);
    await fill(tester, "address", "nas");
    await fill(tester, "port", "abc");
    await next(tester);
    expect(find.text(l.shareInvalidPort), findsOneWidget);
    await fill(tester, "port", "");
    await next(tester);
    await tap(tester, find.text(l.shareGuest));
    await next(tester);
    expect(find.text(l.shareNoUser), findsOneWidget);
  });

  testWidgets("a pasted address is taken apart in the fields", (tester) async {
    await show(tester, RemoteSourceType.webdav);
    await fill(tester, "address", "http://nas:8443/Music");
    await next(tester);
    await tap(tester, find.text(l.libraryBack));
    String text(String key) =>
        tester.widget<TextField>(field(key)).controller!.text;
    expect(text("address"), "nas/Music");
    expect(text("port"), "8443");
    await fill(tester, "address", "other");
    expect(text("port"), isEmpty);
  });

  testWidgets("a password without HTTPS warns and does not block", (
    tester,
  ) async {
    await show(tester, RemoteSourceType.webdav);
    await fill(tester, "address", "nas");
    await tap(tester, find.text(l.shareHttps));
    await next(tester);
    await tap(tester, find.text(l.shareGuest));
    await fill(tester, "user", "ann");
    expect(find.text(l.shareUnencrypted), findsNothing);
    await fill(tester, "password", "pw");
    expect(find.text(l.shareUnencrypted), findsOneWidget);
    await next(tester);
    expect(find.text(l.shareStep(3, l.shareStepFolder)), findsOneWidget);
  });

  testWidgets("a Samba server that lists no shares asks for a path", (
    tester,
  ) async {
    share.tree.remove("/");
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    await next(tester);
    expect(find.text(l.shareNoList), findsOneWidget);
    await next(tester);
    expect(find.text(l.shareNoShare), findsOneWidget);
    await fill(tester, "path", "Music/Albums");
    await next(tester);
    expect(find.text(l.shareStep(4, l.shareStepFinish)), findsOneWidget);
  });

  testWidgets("a typed path that is wrong leaves the way up", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    await next(tester);
    await fill(tester, "path", r"Music\Gone");
    await next(tester);
    expect(find.text(l.shareProblemNoFolder), findsOneWidget);
    await tap(tester, find.byTooltip(l.shareFolderUp));
    expect(find.text("Albums"), findsOneWidget);
    expect(find.text(l.shareProblemNoFolder), findsNothing);
  });

  for (final (what, albums, message) in [
    ("nothing playable", <RemoteEntry>[], l.shareNothing),
    (
      "could not check",
      [const RemoteEntry("Locked", isDirectory: true)],
      l.shareUnchecked,
    ),
  ]) {
    testWidgets("$what is said, and it can still be added", (tester) async {
      share.tree["/Music/Albums"] = albums;
      await show(tester, RemoteSourceType.smb);
      await toFinish(tester);
      expect(find.text(message), findsOneWidget);
      await next(tester);
      expect(manager.remotes, hasLength(1));
    });
  }

  testWidgets("a failed search can be tried again", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await toFinish(tester);
    final albums = share.tree.remove("/Music/Albums")!;
    await tap(tester, find.byKey(const ValueKey("folder-kind")));
    await tap(tester, find.byKey(const ValueKey("folder-kind-music")));
    expect(find.text(l.shareProblemNoFolder), findsOneWidget);
    share.tree["/Music/Albums"] = albums;
    await tap(tester, find.text(l.shareRetry));
    expect(find.text(l.shareFound), findsOneWidget);
  });

  testWidgets(
    "the kind is shown and picked from all of them",
    (tester) async {
      await show(tester, RemoteSourceType.smb);
      await toFinish(tester);
      expect(find.text(l.libraryFolderKindMixed), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey("folder-kind")));
      for (final kind in FolderKind.values) {
        expect(find.byKey(ValueKey("folder-kind-${kind.name}")), findsOne);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "a phone is offered the four kinds with sound",
    (tester) async {
      await show(tester, RemoteSourceType.smb, size: const Size(400, 900));
      await toFinish(tester);
      await tap(tester, find.byKey(const ValueKey("folder-kind")));
      for (final kind in FolderKind.values) {
        expect(
          find.byKey(ValueKey("folder-kind-${kind.name}")),
          handheldFolderKinds.contains(kind) ? findsOne : findsNothing,
        );
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets("the settings follow the chosen kind", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await toFinish(tester);
    expect(find.text(l.sourcePlaybackSettingsTitle), findsNothing);
    await tap(tester, find.byKey(const ValueKey("folder-kind")));
    await tap(tester, find.byKey(const ValueKey("folder-kind-podcasts")));
    expect(find.text(l.sourcePlaybackSettingsTitle), findsOneWidget);
    expect(find.text(l.sourceNotificationSettingsTitle), findsOneWidget);
    expect(find.text(l.sourceDownloadSettingsTitle), findsNothing);
    await next(tester);
    expect(manager.remotes.single.settings, const SourceSettings());
  });

  testWidgets("while a test runs the fields wait, with a spinner", (
    tester,
  ) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    final gate = Completer<void>();
    share.gate = gate.future;
    await tester.tap(field("next"));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(l.shareSigningIn), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(tester.widget<FilledButton>(field("next")).onPressed, isNull);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets("Back goes a step, then leaves", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    await tap(tester, find.byTooltip(l.libraryBack));
    expect(find.text(l.shareStep(1, l.shareStepServer)), findsOneWidget);
    expect(backs, 0);
    await tap(tester, find.byTooltip(l.libraryBack));
    expect(backs, 1);
  });

  testWidgets("the system's back steps back where there is no arrow", (
    tester,
  ) async {
    await show(tester, RemoteSourceType.smb, showBack: false);
    await fill(tester, "address", "nas");
    await next(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l.shareStep(1, l.shareStepServer)), findsOneWidget);
    expect(backs, 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(backs, 1);
  });

  testWidgets("editing says why the password is asked for again", (
    tester,
  ) async {
    final editing = RemoteSourceConfig(
      id: "smb-1",
      type: RemoteSourceType.smb,
      name: "Home",
      server: "smb://nas/Music",
      user: "ann",
    );
    await show(tester, RemoteSourceType.smb, editing: editing);
    await next(tester);
    expect(find.text(l.librarySourcePasswordKeep), findsOneWidget);
    await tap(tester, find.text(l.libraryBack));
    await fill(tester, "address", "other");
    await next(tester);
    expect(find.text(l.librarySourcePasswordKeep), findsNothing);
    expect(find.text(l.sharePasswordNeeded), findsOneWidget);
    await next(tester);
    expect(find.text(l.sharePasswordNeeded), findsOneWidget);
    expect(find.text(l.shareStep(2, l.shareStepSignIn)), findsOneWidget);
  });

  testWidgets("a narrow screen lays out every step", (tester) async {
    final editing = await manager.addShare(
      type: RemoteSourceType.webdav,
      name: "A share with quite a long name to fit",
      url: "webdav://a-rather-long-host-name.example.com/Music/Albums",
      user: "ann",
      password: "pw",
    );
    await show(
      tester,
      RemoteSourceType.webdav,
      editing: editing,
      size: const Size(360, 640),
    );
    for (var step = 0; step < 3; step++) {
      await next(tester);
    }
    expect(find.text(l.shareStep(4, l.shareStepFinish)), findsOneWidget);
  });
}
