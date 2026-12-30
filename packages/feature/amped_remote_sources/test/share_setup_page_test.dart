import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/screens/share_setup_page.dart";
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

/// Only reads the saved password.
class _Api implements RemoteSourcesApi {
  String? password = "kept";

  @override
  Future<Result<String?, AppError>> savedPassword(String id) async =>
      Result.ok(password);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The text field that [field] draws.
Finder _input(Finder field) =>
    find.descendant(of: field, matching: find.byType(TextField));

/// The filled button that [button] draws.
Finder _button(Finder button) =>
    find.descendant(of: button, matching: find.byType(FilledButton));

void main() {
  final l = lookupRemoteSourcesLocalizations(const Locale("en"));
  final shared = lookupAppLocalizations(const Locale("en"));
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
    RemoteSourcesApi? api,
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
          api: api,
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
    expect(find.text(l.shareProblemUnreachableSamba), findsOneWidget);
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
        tester.widget<TextField>(_input(field(key))).controller!.text;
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
    expect(find.text(shared.shareUnencrypted), findsNothing);
    await fill(tester, "password", "pw");
    expect(find.text(shared.shareUnencrypted), findsOneWidget);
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
    expect(find.text(shared.sourceFileNotFound("/Music/Gone")), findsOneWidget);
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
    expect(
      tester.widget<FilledButton>(_button(field("next"))).onPressed,
      isNull,
    );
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

  String text(WidgetTester tester, String key) =>
      tester.widget<TextField>(_input(field(key))).controller!.text;

  Future<void> toSignIn(WidgetTester tester, RemoteSourceType type) async {
    await show(tester, type);
    await fill(tester, "address", "nas");
    await next(tester);
    await tap(tester, find.text(l.shareGuest));
  }

  RemoteSourceConfig saved({FolderKind kind = FolderKind.mixed}) =>
      RemoteSourceConfig(
        id: "smb-1",
        type: RemoteSourceType.smb,
        name: "Home",
        server: "smb://nas/Music",
        user: "ann",
        kind: kind,
      );

  String button(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(of: field("next"), matching: find.byType(Text)),
      )
      .data!;

  testWidgets("the server step says what to type", (tester) async {
    await show(tester, RemoteSourceType.smb);
    expect(find.text(l.shareServerHintSamba), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, RemoteSourceType.webdav);
    expect(find.text(l.shareServerHintWebdav), findsOneWidget);
  });

  testWidgets("the folder and finish buttons say what they do", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    await next(tester);
    expect(button(tester), l.shareUseFolder);
    await tap(tester, find.widgetWithText(ListTile, "Music"));
    await tap(tester, find.widgetWithText(ListTile, "Albums"));
    expect(find.text(l.shareNoFolders), findsOneWidget);
    await next(tester);
    expect(button(tester), l.shareAdd);
    expect(find.text("nas / Music/Albums"), findsOneWidget);
  });

  testWidgets("what is about to be added shows no login", (tester) async {
    await show(tester, RemoteSourceType.webdav);
    await toFinish(tester, host: "https://ann:pw@nas:8443");
    expect(find.text("nas:8443 / Music/Albums"), findsOneWidget);
    expect(find.textContaining("ann"), findsNothing);
  });

  testWidgets("the system's words are small and can be selected", (
    tester,
  ) async {
    unreachable = const SocketException("Connection refused");
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    expect(l.shareProblemUnreachableSamba, isNot(contains("port")));
    final message = tester.widget<Text>(
      find.text(l.shareProblemUnreachableSamba),
    );
    final detail = tester.widget<PlatformSelectableText>(
      find.byType(PlatformSelectableText),
    );
    expect(detail.style!.fontSize, lessThan(message.style!.fontSize!));
  });

  for (final leave in ["cancel", "arrow"]) {
    testWidgets("$leave leaves while a test runs", (tester) async {
      await show(tester, RemoteSourceType.smb);
      await fill(tester, "address", "nas");
      await next(tester);
      final gate = Completer<void>();
      share.gate = gate.future;
      await tester.tap(field("next"));
      await tester.pump();
      await tester.tap(
        leave == "cancel" ? find.text("Cancel") : find.byTooltip(l.libraryBack),
      );
      expect(leave == "cancel" ? done : backs, 1);
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets("an unreadable password offers another try", (tester) async {
    final api = _Api();
    await show(tester, RemoteSourceType.smb, editing: saved(), api: api);
    await next(tester);
    await next(tester);
    await next(tester);
    api.password = null;
    await tap(tester, find.byKey(const ValueKey("folder-kind")));
    await tap(tester, find.byKey(const ValueKey("folder-kind-music")));
    expect(find.text(l.sharePasswordUnreadable), findsOneWidget);
    expect(find.text(l.shareUnchecked), findsNothing);
    api.password = "kept";
    await tap(tester, find.text(l.shareRetry));
    expect(find.text(l.shareFound), findsOneWidget);
  });

  testWidgets("a check without an answer offers another try", (tester) async {
    share.tree["/Music/Albums"] = [
      const RemoteEntry("Locked", isDirectory: true),
    ];
    await show(tester, RemoteSourceType.smb);
    await toFinish(tester);
    share.tree["/Music/Albums/Locked"] = [];
    await tap(tester, find.text(l.shareRetry));
    expect(find.text(l.shareNothing), findsOneWidget);
    expect(find.text(l.shareRetry), findsNothing);
  });

  testWidgets("the SMB version says what it cannot do", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    expect(find.text(l.shareSmbVersionHelp), findsOneWidget);
  });

  testWidgets("a shown password is hidden on another step", (tester) async {
    await toSignIn(tester, RemoteSourceType.smb);
    await fill(tester, "user", "ann");
    await tap(tester, find.byTooltip(l.sourcePasswordShow));
    await next(tester);
    await tap(tester, find.text(l.libraryBack));
    expect(
      tester.widget<TextField>(_input(field("password"))).obscureText,
      isTrue,
    );
  });

  testWidgets("Enter moves on until the last field", (tester) async {
    await toSignIn(tester, RemoteSourceType.smb);
    bool focused(String key) => tester
        .widget<EditableText>(
          find.descendant(
            of: field(key),
            matching: find.byType(EditableText),
          ),
        )
        .focusNode
        .hasFocus;
    await fill(tester, "user", "ann");
    for (final (from, to) in [("user", "password"), ("password", "domain")]) {
      await tester.showKeyboard(field(from));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(focused(to), isTrue);
      expect(find.text(l.shareStep(2, l.shareStepSignIn)), findsOneWidget);
    }
    await tester.showKeyboard(field("domain"));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(l.shareStep(3, l.shareStepFolder)), findsOneWidget);
  });

  testWidgets("a path typed before does not survive another server", (
    tester,
  ) async {
    await show(tester, RemoteSourceType.smb);
    await fill(tester, "address", "nas");
    await next(tester);
    await next(tester);
    await fill(tester, "path", "Gone");
    await tap(tester, find.text(l.libraryBack));
    await tap(tester, find.text(l.libraryBack));
    await fill(tester, "address", "other");
    await next(tester);
    await next(tester);
    expect(text(tester, "path"), isEmpty);
  });

  testWidgets("podcast settings do not follow to another kind", (tester) async {
    await show(tester, RemoteSourceType.smb);
    await toFinish(tester);
    Future<void> kind(FolderKind kind) async {
      await tap(tester, find.byKey(const ValueKey("folder-kind")));
      await tap(tester, find.byKey(ValueKey("folder-kind-${kind.name}")));
    }

    await kind(FolderKind.podcasts);
    await tap(tester, find.text(l.sourceNotifyNewEpisodes));
    await kind(FolderKind.music);
    await next(tester);
    expect(manager.remotes.single.settings, const SourceSettings.music());
  });

  testWidgets("editing on a 390 px phone keeps every button", (tester) async {
    await show(
      tester,
      RemoteSourceType.smb,
      editing: saved(),
      size: const Size(390, 800),
    );
    await next(tester);
    await fill(tester, "password", "pw");
    await next(tester);
    expect(button(tester), l.shareUseFolder);
    expect(tester.takeException(), isNull);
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
