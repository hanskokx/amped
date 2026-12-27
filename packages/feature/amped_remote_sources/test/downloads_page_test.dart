import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _FakeDownloads extends ChangeNotifier implements DownloadService {
  _FakeDownloads(this._records);
  List<DownloadRecord> _records;
  final List<String> removed = [];

  @override
  List<DownloadRecord> get records => _records;
  @override
  int get totalBytes => _records.fold(0, (sum, r) => sum + r.bytes);
  @override
  Future<void> remove(Iterable<String> locations) async {
    removed.addAll(locations);
    _records = [
      for (final r in _records)
        if (!locations.contains(r.location)) r,
    ];
    notifyListeners();
  }

  @override
  Future<void> removeAll() => remove([for (final r in _records) r.location]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DownloadRecord _record(String id, int bytes, {bool podcast = true}) =>
    DownloadRecord(
      podcast: podcast,
      location: "amped-source://s/$id",
      title: "Episode $id",
      group: "s",
      groupName: "Show",
      fileName: "$id.mp3",
      status: DownloadStatus.done,
      added: DateTime(2026),
      bytes: bytes,
    );

Widget _app(
  DownloadService downloads, {
  double? Function(String)? listened,
  DownloadSettings? settings,
  int? free = 3 * 1024 * 1024,
}) => MaterialApp(
  localizationsDelegates: const [
    ...AppLocalizations.localizationsDelegates,
    RemoteSourcesLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: DownloadsPage(
      downloads: downloads,
      listened: listened,
      settings: settings,
      space: () async => free == null ? null : (total: free * 2, free: free),
    ),
  ),
);

void main() {
  test("formatBytes", () {
    expect(formatBytes(0), "0 B");
    expect(formatBytes(1536), "1.5 KB");
    expect(formatBytes(5 * 1024 * 1024), "5.0 MB");
    expect(formatBytes(3 * 1024 * 1024 * 1024), "3.0 GB");
  });

  testWidgets("shows the storage as a bar of our use, others' and free", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_FakeDownloads([_record("a", 1024 * 1024)])),
    );
    await tester.pump();
    expect(find.text("3.0 MB free of 6.0 MB"), findsOneWidget);
    expect(find.text("Podcasts · 1.0 MB"), findsOneWidget);
    expect(find.text("Other apps and system · 2.0 MB"), findsOneWidget);
    expect(find.text("Free · 3.0 MB"), findsOneWidget);
    final ours = tester.getSize(
      find.byKey(const ValueKey(("storage", "Podcasts"))),
    );
    final others = tester.getSize(
      find.byKey(const ValueKey(("storage", "Other apps and system"))),
    );
    expect(others.width, closeTo(ours.width * 2, 1));
  });

  testWidgets("the storage shows with nothing downloaded", (tester) async {
    await tester.pumpWidget(_app(_FakeDownloads([])));
    await tester.pump();
    expect(find.text("3.0 MB free of 6.0 MB"), findsOneWidget);
    expect(find.text("Nothing is downloaded."), findsOneWidget);
  });

  testWidgets("opens with a header, as other Preferences pages do", (
    tester,
  ) async {
    await tester.pumpWidget(_app(_FakeDownloads([])));
    await tester.pump();
    final header = find.byType(PreferencesPageHeader);
    expect(header, findsOneWidget);
    expect(
      find.descendant(of: header, matching: find.text("Downloads")),
      findsOneWidget,
    );
  });

  testWidgets("boxes the storage under its own heading", (tester) async {
    await tester.pumpWidget(_app(_FakeDownloads([])));
    await tester.pump();
    final group = find.ancestor(
      of: find.text("3.0 MB free of 6.0 MB"),
      matching: find.byType(PreferencesGroup),
    );
    expect(group, findsOneWidget);
    expect(
      find.descendant(of: group, matching: find.text("Storage")),
      findsOneWidget,
    );
  });

  testWidgets("is as wide as the other Preferences pages", (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_FakeDownloads([])));
    await tester.pump();
    expect(
      tester.getSize(find.byType(PreferencesGroup)).width,
      maxPreferencesWidth - 24,
    );
  });

  testWidgets("music and podcasts are listed apart", (tester) async {
    await tester.pumpWidget(
      _app(
        _FakeDownloads([
          _record("a", 1024),
          _record("b", 1024, podcast: false),
        ]),
      ),
    );
    await tester.pump();
    expect(find.text("Podcasts"), findsOneWidget);
    expect(find.text("Music"), findsOneWidget);
  });

  testWidgets("a long list is grouped by show", (tester) async {
    await tester.pumpWidget(
      _app(
        _FakeDownloads([for (var i = 0; i < 9; i++) _record("$i", 1024)]),
      ),
    );
    await tester.pump();
    expect(find.byType(ExpansionTile), findsOneWidget);
  });

  testWidgets("an episode shows how much was listened to, green when done", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _FakeDownloads([_record("a", 1024), _record("b", 1024)]),
        listened: (location) => location.endsWith("/a") ? 0.4 : 1,
      ),
    );
    await tester.pump();
    expect(find.text("40% listened"), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text("Listened"), findsNothing);
  });

  testWidgets("swiping an item away deletes it", (tester) async {
    final downloads = _FakeDownloads([
      _record("a", 1024),
      _record("b", 1024),
    ]);
    await tester.pumpWidget(_app(downloads));
    await tester.pump();
    await tester.drag(find.text("Episode a"), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(downloads.removed, ["amped-source://s/a"]);
    expect(find.text("Episode a"), findsNothing);
  });

  testWidgets("long-pressing picks items; only then can they be deleted", (
    tester,
  ) async {
    final downloads = _FakeDownloads([
      _record("a", 1024),
      _record("b", 1024),
      _record("c", 1024),
    ]);
    await tester.pumpWidget(
      _app(downloads, listened: (location) => location.endsWith("/b") ? 1 : 0),
    );
    await tester.pump();
    expect(find.text("Delete selected"), findsNothing);

    await tester.longPress(find.text("Episode a"));
    await tester.pump();
    expect(find.text("1 selected"), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(3));

    await tester.tap(find.text("Select listened"));
    await tester.pump();
    expect(find.text("1 selected"), findsOneWidget);
    await tester.tap(find.text("Select all"));
    await tester.pump();
    expect(find.text("3 selected"), findsOneWidget);

    await tester.tap(find.text("Episode c"));
    await tester.pump();
    expect(find.text("2 selected"), findsOneWidget);

    await tester.tap(find.text("Delete selected"));
    await tester.pumpAndSettle();
    expect(
      downloads.removed,
      unorderedEquals([
        "amped-source://s/a",
        "amped-source://s/b",
      ]),
    );
    expect(find.text("Delete selected"), findsNothing);
  });

  testWidgets("shows an empty message", (tester) async {
    await tester.pumpWidget(_app(_FakeDownloads([])));
    expect(find.text("Nothing is downloaded."), findsOneWidget);
  });

  testWidgets("its settings follow the list, until items are picked", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        _FakeDownloads([_record("a", 1024)]),
        settings: DownloadSettings(MemoryKeyValueStore()),
      ),
    );
    await tester.pump();
    expect(find.byType(PreferencesGroupView), findsWidgets);

    await tester.longPress(find.text("Episode a"));
    await tester.pump();
    expect(find.byType(PreferencesGroupView), findsNothing);
    await tester.tap(find.byTooltip("Cancel"));
    await tester.pump();
    expect(find.byType(PreferencesGroupView), findsWidgets);
  });
}
