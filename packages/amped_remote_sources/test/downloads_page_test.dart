import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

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

DownloadRecord _record(String id, int bytes) => DownloadRecord(
  location: "amped-source://s/$id",
  title: "Episode $id",
  group: "s",
  groupName: "Show",
  fileName: "$id.mp3",
  status: DownloadStatus.done,
  added: DateTime(2026),
  bytes: bytes,
);

Widget _app(DownloadService downloads) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: DownloadsPage(downloads: downloads)),
);

void main() {
  test("formatBytes", () {
    expect(formatBytes(0), "0 B");
    expect(formatBytes(1536), "1.5 KB");
    expect(formatBytes(5 * 1024 * 1024), "5.0 MB");
    expect(formatBytes(3 * 1024 * 1024 * 1024), "3.0 GB");
  });

  testWidgets("lists downloads with the total and deletes one", (tester) async {
    final downloads = _FakeDownloads([
      _record("a", 1024 * 1024),
      _record("b", 2 * 1024 * 1024),
    ]);
    await tester.pumpWidget(_app(downloads));
    expect(find.text("Using 3.0 MB"), findsOneWidget);
    expect(find.text("Episode a"), findsOneWidget);
    expect(find.text("Show · 2.0 MB"), findsOneWidget);

    await tester.tap(find.byTooltip("Delete").first);
    await tester.pump();
    expect(downloads.removed, hasLength(1));
    expect(find.byType(ListTile), findsOneWidget);
  });

  testWidgets("shows an empty message", (tester) async {
    await tester.pumpWidget(_app(_FakeDownloads([])));
    expect(find.text("Nothing is downloaded."), findsOneWidget);
  });
}
