import "package:amped/src/dialogs/unsubscribe_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Sources extends Fake implements LibrarySourceManager {
  _Sources({required this.done});

  final int done;
  final List<({bool files, bool downloads})> calls = [];

  @override
  ({int count, int bytes}) downloadsOfPodcast(ServerPodcast podcast) =>
      (count: done, bytes: 2048);

  @override
  Future<void> unsubscribeFromServer(
    ServerPodcast podcast, {
    required bool deleteFiles,
    required bool removeDownloads,
  }) async => calls.add((files: deleteFiles, downloads: removeDownloads));
}

void main() {
  const podcast = ServerPodcast(
    sourceId: "s",
    server: "Shelf",
    itemId: "show",
    title: "News",
    episodes: [],
  );
  final downloadsBox = find.byKey(const ValueKey("unsubscribe-downloads"));

  Future<int Function()> show(WidgetTester tester, _Sources sources) async {
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: UnsubscribePage(
            sources: sources,
            podcast: podcast,
            onClose: () => closed++,
          ),
        ),
      ),
    );
    return () => closed;
  }

  testWidgets("keeps the files and downloads unless ticked", (tester) async {
    final sources = _Sources(done: 2);
    final closed = await show(tester, sources);
    await tester.tap(find.byKey(const ValueKey("unsubscribe-confirm")));
    await tester.pumpAndSettle();
    expect(sources.calls, [(files: false, downloads: false)]);
    expect(closed(), 1);
  });

  testWidgets("passes on what was ticked", (tester) async {
    final sources = _Sources(done: 2);
    await show(tester, sources);
    await tester.tap(downloadsBox);
    await tester.tap(find.byKey(const ValueKey("unsubscribe-files")));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey("unsubscribe-confirm")));
    await tester.pumpAndSettle();
    expect(sources.calls, [(files: true, downloads: true)]);
  });

  testWidgets("asks about downloads only when there are some", (tester) async {
    await show(tester, _Sources(done: 0));
    expect(downloadsBox, findsNothing);
  });
}
