import "dart:ui" show Locale;

import "package:amped/src/common/item_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Credentials extends Fake implements RemoteCredentialStore {}

void main() {
  late AppLocalizations text;
  late LibrarySourceManager sources;

  setUp(() async {
    text = await AppLocalizations.delegate.load(const Locale("en"));
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(),
      credentials: _Credentials(),
    );
  });

  test("a file on the device is a local file", () {
    expect(
      ItemInfo.sourceLabel("/music/a.mp3", text, sources),
      text.itemInfoSourceLocal,
    );
  });

  test("a web address is a stream", () {
    expect(
      ItemInfo.sourceLabel("https://radio.example/live", text, sources),
      text.itemInfoSourceStream,
    );
  });

  test("a picked file's content address is a local file", () {
    expect(
      ItemInfo.sourceLabel("content://media/external/video/1", text, sources),
      text.itemInfoSourceLocal,
    );
  });

  test("a track of a source that is gone has an unknown source", () {
    final location = SourceLocation.build("gone", "1");

    expect(
      ItemInfo.sourceLabel(location, text, sources),
      text.itemInfoSourceUnknown,
    );
    expect(ItemInfo.serverOf(location, sources), isNull);
  });

  test("a playlist entry's title, length and source are described", () {
    final entry = PlaylistEntry("https://radio.example/live")
      ..duration = const Duration(minutes: 3, seconds: 5);

    final info = ItemInfo.of(
      entry.location,
      text: text,
      sources: sources,
      entry: entry,
    );

    expect(info.source, text.itemInfoSourceStream);
    expect(info.length, const Duration(minutes: 3, seconds: 5));
    expect(info.location, entry.location);
  });
}
