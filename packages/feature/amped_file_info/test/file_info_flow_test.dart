import "dart:convert";
import "dart:typed_data";

import "package:amped_file_info/amped_file_info.dart";
import "package:amped_file_info/src/widgets/fingerprint_image.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_tags/amped_tags.dart";
import "package:chromaprint_dart/chromaprint_dart.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const tags = FileTags(
    format: TagFormat.wav,
    tagTypes: ["RIFF INFO"],
    fields: {TagField.title: "Old", TagField.artist: "Band"},
    raw: [TagEntry("INAM", "Old"), TagEntry("IART", "Band")],
    editable: {TagField.title, TagField.artist, TagField.comment},
    stream: StreamInfo(fileSize: 1234, sampleRate: 44100, channels: 2),
  );

  final png = base64.decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD"
    "hgGAWjR9awAAAABJRU5ErkJggg==",
  );
  final front = EmbeddedPicture(
    type: ArtworkType.frontCover,
    mimeType: "image/png",
    data: png,
  );

  /// The pictures each save passed (null: left alone).
  late List<List<EmbeddedPicture>?> savedPictures;
  late List<EmbeddedPicture> exported;
  late List<Id3Edit?> savedId3;

  /// The audiobook cover searches made, as "author / book".
  late List<String> bookSearches;

  Future<(List<Map<TagField, String>>, List<bool>)> pump(
    WidgetTester tester, {
    FileTags fileTags = tags,
    FilePictures pictures = const FilePictures([], editable: true),
    bool canEdit = true,
    AudiobookInfo? book,
    VideoInfo? video,
    List<Uint8List?> opened = const [],
    TagLookupFn? lookup,
    Future<Uint8List?> Function({
      required String artist,
      required String album,
    })?
    download,
  }) async {
    final saved = <Map<TagField, String>>[];
    final closed = <bool>[];
    savedPictures = [];
    savedId3 = [];
    exported = [];
    bookSearches = [];
    final toOpen = [...opened];
    tester.view.physicalSize = const Size(600, 410);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          FileInfoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FileInfoFlow(
            path: "/music/a.wav",
            canEdit: canEdit,
            lookup: lookup,
            read: (_) async => fileTags,
            readPictures: (_) async => pictures,
            readBook: (_) async => book,
            video: video != null,
            readVideo: (_) async => video,
            downloadBookImage: ({required artist, required album}) async {
              bookSearches.add("$artist / $album");
              return null;
            },
            save: (path, changes, {pictures, id3}) async {
              saved.add(changes);
              savedPictures.add(pictures);
              savedId3.add(id3);
            },
            openImage: () async => toOpen.removeAt(0),
            downloadImage:
                download ?? ({required artist, required album}) async => null,
            makeFileIcon: (cover) async => Uint8List.fromList([...cover, 0]),
            exportImage: (picture) async => exported.add(picture),
            onClose: ({required ok}) => closed.add(ok),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (saved, closed);
  }

  PlatformTextField field(WidgetTester tester, TagField f) =>
      tester.widget<PlatformTextField>(find.byKey(ValueKey(f)));

  testWidgets("tags that cannot be written offer no lookup", (tester) async {
    await pump(
      tester,
      fileTags: const FileTags(
        format: TagFormat.mp4,
        tagTypes: ["MP4"],
        fields: {TagField.title: "Book"},
        raw: [TagEntry("©nam", "Book")],
        editable: {},
      ),
      pictures: const FilePictures([], editable: false),
      lookup: (path, {cachedFingerprint = ""}) => Future.error("unused"),
    );
    expect(find.textContaining("MPEG-4"), findsOneWidget);
    expect(find.text("Book"), findsOneWidget);
    final lookUp = find.widgetWithText(
      PlatformOutlinedButton,
      "Look up tags...",
    );
    expect(tester.widget<PlatformOutlinedButton>(lookUp).onPressed, isNull);
  });

  testWidgets("no picture type to choose when the file keeps none", (
    tester,
  ) async {
    await pump(
      tester,
      pictures: const FilePictures([], editable: true, keepsTypes: false),
    );
    await tester.tap(find.text("Artwork"));
    await tester.pumpAndSettle();
    final types = tester.widget<PlatformDropdownButton<ArtworkType>>(
      find.byKey(const ValueKey("artworkType")),
    );
    expect(types.onChanged, isNull);
  });

  const novel = AudiobookInfo(
    book: "The Magicians",
    author: "Lev Grossman",
    narrator: "Mark Bramhall",
    series: "The Magicians #1",
    year: "2009",
    description: "Quentin is brilliant.",
    chapters: [
      Chapter(start: Duration.zero, title: "Opening Credits"),
      Chapter(start: Duration(hours: 1, seconds: 5), title: "Brooklyn"),
    ],
  );

  testWidgets("an audiobook shows its book instead of the music fields", (
    tester,
  ) async {
    final (saved, _) = await pump(
      tester,
      book: novel,
      lookup: (path, {cachedFingerprint = ""}) => Future.error("unused"),
    );
    for (final text in [
      "Author",
      "Lev Grossman",
      "Narrator",
      "Mark Bramhall",
      "Series",
      "The Magicians #1",
      "Quentin is brilliant.",
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text("BPM"), findsNothing);
    expect(find.byKey(const ValueKey(TagField.title)), findsNothing);
    expect(find.text("Look up tags..."), findsNothing);
    // What nothing names has no row.
    expect(find.text("Publisher"), findsNothing);

    await tester.tap(find.text("Chapters (2)"));
    await tester.pumpAndSettle();
    expect(find.text("Brooklyn"), findsOneWidget);
    expect(find.text("1:00:05"), findsOneWidget);

    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
  });

  testWidgets("an audiobook leaves out what only repeats itself", (
    tester,
  ) async {
    await pump(
      tester,
      book: const AudiobookInfo(
        book: "Baptism of Fire",
        title: "Baptism of Fire: The Witcher, Book 3 (Unabridged)",
        genre: "Audiobook",
      ),
    );
    expect(find.text("Baptism of Fire"), findsOneWidget);
    expect(find.text("Title"), findsNothing);
    expect(find.text("Genre"), findsNothing);
  });

  testWidgets("an audiobook keeps a title that names a part", (tester) async {
    await pump(
      tester,
      book: const AudiobookInfo(
        book: "Siege and Storm",
        title: "Siege and Storm (Unabridged) Part 2",
      ),
    );
    expect(find.text("Siege and Storm (Unabridged) Part 2"), findsOneWidget);
  });

  testWidgets("an audiobook's cover is searched by author and book", (
    tester,
  ) async {
    await pump(tester, book: novel);
    await tester.tap(find.text("Artwork"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Download"));
    await tester.pumpAndSettle();
    expect(bookSearches, ["Lev Grossman / The Magicians"]);
  });

  testWidgets("a movie shows its details instead of the music fields", (
    tester,
  ) async {
    final (saved, _) = await pump(
      tester,
      video: const VideoInfo(
        title: "Solo",
        year: "2018",
        director: "Ron Howard",
        cast: "Alden Ehrenreich (Han Solo)",
        plot: "Han meets Chewbacca.",
        duration: Duration(minutes: 1, seconds: 30),
        resolution: (width: 1920, height: 1080),
      ),
      lookup: (path, {cachedFingerprint = ""}) => Future.error("unused"),
    );
    for (final text in [
      "Video",
      "Solo",
      "2018",
      "Director",
      "Ron Howard",
      "Alden Ehrenreich (Han Solo)",
      "Plot",
      "Han meets Chewbacca.",
      "Length",
      "1:30",
      "Resolution",
      "1920x1080",
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text("BPM"), findsNothing);
    expect(find.text("Artwork"), findsNothing);
    expect(find.text("Look up tags..."), findsNothing);
    expect(find.text("Show"), findsNothing);
    // A long cast must not push the plot out of sight.
    expect(
      tester.getTopLeft(find.text("Han meets Chewbacca.")).dy,
      lessThan(tester.getTopLeft(find.text("Alden Ehrenreich (Han Solo)")).dy),
    );

    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
  });

  testWidgets("an episode of a file with no readable tags", (tester) async {
    await pump(
      tester,
      fileTags: const FileTags.unreadable(
        TagFormat.unknown,
        TagFailure.problem(TagProblem.unsupportedFileType),
      ),
      video: const VideoInfo(
        show: "Andor",
        season: "1",
        episode: "2",
        title: "That Would Be Me",
        chapters: [Chapter(start: Duration.zero, title: "")],
      ),
    );
    for (final text in ["Andor", "Season", "Episode", "That Would Be Me"]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text("Advanced"), findsNothing);
    expect(find.textContaining("WAV"), findsOneWidget);

    await tester.tap(find.text("Chapters (1)"));
    await tester.pumpAndSettle();
    expect(find.text("Chapter 1"), findsOneWidget);
  });

  testWidgets("shows the tags and saves only what changed", (tester) async {
    final (saved, closed) = await pump(tester);

    expect(field(tester, TagField.title).controller!.text, "Old");
    expect(field(tester, TagField.artist).controller!.text, "Band");
    expect(find.textContaining("Size: 1234 bytes"), findsOneWidget);
    expect(find.textContaining("Stereo"), findsOneWidget);
    // WAV INFO has no album artist field.
    expect(field(tester, TagField.albumArtist).enabled, isFalse);
    expect(field(tester, TagField.title).enabled, isTrue);

    await tester.enterText(find.byKey(const ValueKey(TagField.title)), "New");
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();

    expect(saved, [
      {TagField.title: "New"},
    ]);
    expect(closed, [true]);
  });

  testWidgets("OK without changes saves nothing; Esc cancels", (
    tester,
  ) async {
    final (saved, closed) = await pump(tester);
    await tester.tap(find.text("OK"));
    await tester.pump();
    expect(saved, isEmpty);
    expect(closed, [true]);

    await tester.tap(find.byKey(const ValueKey(TagField.title)));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, [true, false]);
  });

  testWidgets("the Advanced tab lists the raw tags", (tester) async {
    await pump(tester);
    await tester.tap(find.text("Advanced"));
    await tester.pumpAndSettle();
    expect(find.text("INAM"), findsOneWidget);
    expect(find.text("IART"), findsOneWidget);
  });

  testWidgets("the Advanced tab draws an AcoustID fingerprint", (
    tester,
  ) async {
    // About 2 minutes: far wider than the window, one pixel per column.
    const sampleRate = 11025;
    final samples = Int16List(sampleRate * 120);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = (i * 2654435761) & 0xffff;
    }
    final fingerprint = Chromaprint()
        .fingerprint(samples, sampleRate: sampleRate)
        .toString();
    await pump(
      tester,
      fileTags: FileTags(
        format: TagFormat.mp3,
        tagTypes: const ["ID3v2.4"],
        fields: const {},
        raw: [
          TagEntry("TXXX", "Acoustid Fingerprint: $fingerprint"),
          TagEntry("ACOUSTID_FINGERPRINT", fingerprint),
          // Not a fingerprint after all: shown as text.
          const TagEntry("ACOUSTID_FINGERPRINT", "garbage!"),
          const TagEntry("TXXX", "MusicBrainz Album Id: x"),
        ],
        editable: const {},
      ),
    );
    await tester.tap(find.text("Advanced"));
    await tester.pumpAndSettle();

    final images = tester.widgetList<FingerprintImage>(
      find.byType(FingerprintImage),
    );
    expect(images, hasLength(2));
    for (final image in images) {
      expect(image.png, Fingerprint(fingerprint).png);
      expect(image.semanticLabel, fingerprint);
    }
    // Stretched to its cell, never past the 600-pixel window.
    final pictures = find.descendant(
      of: find.byType(FingerprintImage),
      matching: find.byType(RawImage),
    );
    expect(pictures, findsNWidgets(2));
    for (final element in pictures.evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(rect.height, 64);
      expect(rect.left, greaterThan(0));
      expect(rect.right, lessThanOrEqualTo(600));
    }
    expect(find.text("AcoustID Fingerprint"), findsNWidgets(2));
    expect(find.textContaining(fingerprint), findsNothing);
    expect(find.text("garbage!"), findsOneWidget);
    expect(find.text("MusicBrainz Album Id: x"), findsOneWidget);
  });

  test("fingerprint tag items are recognised in every format", () {
    expect(fingerprintOfTagEntry("ACOUSTID_FINGERPRINT", "AQA"), "AQA");
    expect(fingerprintOfTagEntry("acoustid_fingerprint", "AQA "), "AQA");
    expect(fingerprintOfTagEntry("TXXX", "Acoustid Fingerprint: AQA"), "AQA");
    expect(
      fingerprintOfTagEntry(
        "----:com.apple.iTunes:Acoustid Fingerprint",
        "AQA",
      ),
      "AQA",
    );
    expect(fingerprintOfTagEntry("TXXX", "Acoustid Id: x"), isNull);
    expect(fingerprintOfTagEntry("TIT2", "AQA"), isNull);
    expect(fingerprintPngOrNull(""), isNull);
    expect(fingerprintPngOrNull("AQ"), isNull);
  });

  Future<void> openArtwork(WidgetTester tester) async {
    await tester.tap(find.text("Artwork"));
    await tester.pumpAndSettle();
  }

  testWidgets("the Artwork tab shows the file's pictures", (tester) async {
    await pump(
      tester,
      pictures: FilePictures([
        EmbeddedPicture(
          type: ArtworkType.backCover,
          mimeType: "image/jpeg",
          data: Uint8List(4),
        ),
        front,
      ], editable: true),
    );
    await openArtwork(tester);
    expect(find.text("Back cover"), findsOneWidget);
    // The front cover is selected first.
    expect(
      find.text("Front cover: 1x1, origin: embedded, type: png"),
      findsOneWidget,
    );
    await tester.tap(find.text("Back cover"));
    await tester.pump();
    expect(
      find.text("Back cover: ?x?, origin: embedded, type: jpeg"),
      findsOneWidget,
    );
    await tester.tap(find.text("Save As..."));
    await tester.pump();
    expect(exported.single.type, ArtworkType.backCover);

    // Nothing changed: OK leaves the pictures alone.
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(savedPictures, isEmpty);
  });

  testWidgets("loads, replaces and deletes pictures, saved on OK", (
    tester,
  ) async {
    final (saved, closed) = await pump(
      tester,
      opened: [png, Uint8List.fromList(utf8.encode("not an image")), png],
    );
    await openArtwork(tester);
    expect(find.text("(no image)"), findsOneWidget);
    expect(
      tester
          .widget<PlatformOutlinedButton>(
            find.widgetWithText(PlatformOutlinedButton, "Delete"),
          )
          .onPressed,
      isNull,
    );

    // A front cover (the default type).
    await tester.tap(find.text("Choose..."));
    await tester.pumpAndSettle();
    expect(find.textContaining("Front cover: 1x1"), findsOneWidget);

    // Not an image: nothing added.
    await tester.tap(find.text("Choose..."));
    await tester.pumpAndSettle();
    expect(
      find.text("That file isn't an image amped can embed."),
      findsOneWidget,
    );

    // A back cover.
    await tester.tap(find.byKey(const ValueKey("artworkType")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Back cover").last);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Choose..."));
    await tester.pumpAndSettle();
    expect(find.textContaining("Back cover: 1x1"), findsOneWidget);
    // In the list and in the type box.
    expect(find.text("Back cover"), findsWidgets);

    // Delete it again.
    await tester.tap(find.text("Delete"));
    await tester.pumpAndSettle();
    // The selection moves to the file icon made from the front cover.
    expect(find.textContaining("File icon (32x32 PNG):"), findsOneWidget);

    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(saved, [<TagField, String>{}]);
    // The first front cover also became the missing file icon.
    expect(savedPictures.single!.map((p) => p.type), [
      ArtworkType.frontCover,
      ArtworkType.fileIcon,
    ]);
    expect(savedPictures.single!.first.data, png);
    expect(savedPictures.single!.last.data, [...png, 0]);
    expect(closed, [true]);
  });

  testWidgets("a new front cover replaces an existing file icon", (
    tester,
  ) async {
    await pump(
      tester,
      pictures: FilePictures([
        EmbeddedPicture(
          type: ArtworkType.fileIcon,
          mimeType: "image/png",
          data: Uint8List.fromList([1, 2, 3]),
        ),
      ], editable: true),
      opened: [png],
    );
    await openArtwork(tester);
    await tester.tap(find.text("Choose..."));
    await tester.pumpAndSettle();
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(savedPictures.single!.map((p) => p.type), [
      ArtworkType.fileIcon,
      ArtworkType.frontCover,
    ]);
    expect(savedPictures.single!.first.data, [...png, 0]);
  });

  testWidgets("Download fetches the cover for the Artist and Album fields", (
    tester,
  ) async {
    final asked = <(String, String)>[];
    await pump(
      tester,
      fileTags: const FileTags(
        format: TagFormat.flac,
        tagTypes: ["Vorbis"],
        fields: {TagField.artist: "Band"},
        raw: [],
        editable: {TagField.artist, TagField.album},
      ),
      download: ({required artist, required album}) async {
        asked.add((artist, album));
        return artist == "Band" && album == "Disc" ? png : null;
      },
    );
    await tester.enterText(find.byKey(const ValueKey(TagField.album)), "Disc");
    await openArtwork(tester);
    await tester.tap(find.text("Download"));
    await tester.pumpAndSettle();
    expect(asked, [("Band", "Disc")]);
    expect(find.textContaining("Front cover: 1x1"), findsOneWidget);

    // Nothing found: said so, and the picture stays.
    await tester.tap(find.byKey(const ValueKey("artworkType")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Back cover").last);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Basic Info"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey(TagField.album)), "x");
    await openArtwork(tester);
    await tester.tap(find.text("Download"));
    await tester.pumpAndSettle();
    expect(find.textContaining("No artwork found"), findsOneWidget);
  });

  testWidgets("deleting the only picture saves none; Cancel saves nothing", (
    tester,
  ) async {
    var (saved, closed) = await pump(
      tester,
      pictures: FilePictures([front], editable: true),
    );
    await openArtwork(tester);
    await tester.tap(find.text("Delete"));
    await tester.pumpAndSettle();
    expect(find.text("(no image)"), findsOneWidget);
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(closed, [false]);

    (saved, closed) = await pump(
      tester,
      pictures: FilePictures([front], editable: true),
    );
    await openArtwork(tester);
    await tester.tap(find.text("Delete"));
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(savedPictures, [<EmbeddedPicture>[]]);
  });

  testWidgets("a file that can't hold pictures", (tester) async {
    await pump(
      tester,
      pictures: FilePictures([front], editable: false),
    );
    await openArtwork(tester);
    expect(find.text("Pictures can't be stored in this file."), findsOneWidget);
    for (final label in ["Choose...", "Change...", "Delete"]) {
      expect(
        tester
            .widget<PlatformOutlinedButton>(
              find.widgetWithText(PlatformOutlinedButton, label),
            )
            .onPressed,
        isNull,
        reason: label,
      );
    }
    expect(
      tester
          .widget<PlatformOutlinedButton>(
            find.widgetWithText(PlatformOutlinedButton, "Save As..."),
          )
          .onPressed,
      isNotNull,
    );
  });

  const mp3 = FileTags(
    format: TagFormat.mp3,
    tagTypes: ["ID3v1", "ID3v2.3"],
    fields: {TagField.title: "Long title", TagField.artist: "Band"},
    raw: [],
    editable: {...TagField.values},
    id3v1: {TagField.title: "Short", TagField.artist: "Band"},
    id3v2: {TagField.title: "Long title", TagField.artist: "Band"},
  );

  testWidgets("read-only File Info disables metadata and artwork edits", (
    tester,
  ) async {
    final (saved, closed) = await pump(
      tester,
      fileTags: mp3,
      pictures: FilePictures([front], editable: true),
      canEdit: false,
    );

    expect(field(tester, TagField.title).enabled, isFalse);
    await tester.tap(find.text("ID3v1"));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PlatformCheckboxListTile>(
            find.byKey(const ValueKey("id3v1.include")),
          )
          .onChanged,
      isNull,
    );
    expect(
      tester
          .widget<PlatformOutlinedButton>(
            find.byKey(const ValueKey("id3v1.copy")),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<PlatformTextField>(
            find.byKey(const ValueKey("id3v1.title")),
          )
          .enabled,
      isFalse,
    );

    await openArtwork(tester);
    for (final label in ["Choose...", "Download", "Change...", "Delete"]) {
      expect(
        tester
            .widget<PlatformOutlinedButton>(
              find.widgetWithText(PlatformOutlinedButton, label),
            )
            .onPressed,
        isNull,
        reason: label,
      );
    }

    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(closed, [true]);
  });

  testWidgets("an MP3's ID3v1 and ID3v2 tabs are edited apart", (
    tester,
  ) async {
    final (saved, _) = await pump(tester, fileTags: mp3);
    await tester.tap(find.text("ID3v1"));
    await tester.pumpAndSettle();
    PlatformTextField v1(String name) =>
        tester.widget<PlatformTextField>(find.byKey(ValueKey("id3v1.$name")));
    expect(v1("title").controller!.text, "Short");

    await tester.enterText(find.byKey(const ValueKey("id3v1.title")), "Tiny");
    await tester.tap(find.text("ID3v2"));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PlatformTextField>(find.byKey(const ValueKey("id3v2.title")))
          .controller!
          .text,
      "Long title",
    );
    // Untick ID3v2.
    await tester.tap(find.byKey(const ValueKey("id3v2.include")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();

    expect(saved, [<TagField, String>{}]);
    final edit = savedId3.single!;
    expect(edit.v1, {TagField.title: "Tiny"});
    expect(edit.v2, isEmpty);
    expect(edit.includeV1, isNull);
    expect(edit.includeV2, false);
  });

  testWidgets("Copy to ID3v2 fills the ID3v2 tab from ID3v1", (tester) async {
    await pump(tester, fileTags: mp3);
    await tester.tap(find.text("ID3v1"));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey("id3v1.copy")));
    await tester.tap(find.byKey(const ValueKey("id3v1.copy")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("ID3v2"));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PlatformTextField>(find.byKey(const ValueKey("id3v2.title")))
          .controller!
          .text,
      "Short",
    );
  });

  testWidgets("other formats have no ID3 tabs", (tester) async {
    await pump(tester);
    expect(find.text("ID3v1"), findsNothing);
    expect(find.text("ID3v2"), findsNothing);
  });
}
