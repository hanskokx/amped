import "dart:convert";
import "dart:typed_data";

import "package:amped_file_info/src/api/file_info_api.dart";
import "package:amped_file_info/src/bloc/file_info_bloc.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const tags = FileTags(
    format: TagFormat.wav,
    tagTypes: ["RIFF INFO"],
    fields: {TagField.title: "Old"},
    raw: [TagEntry("INAM", "Old")],
    editable: {TagField.title},
    stream: StreamInfo(fileSize: 1, sampleRate: 44100, channels: 2),
  );
  final png = Uint8List.fromList(
    base64.decode(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD"
      "hgGAWjR9awAAAABJRU5ErkJggg==",
    ),
  );

  late List<Map<TagField, String>> saved;
  late List<String> stored;

  FileInfoBloc make({
    FilePictures pictures = const FilePictures([], editable: true),
    Future<void> Function()? failSave,
    Uint8List? download,
    Future<Uint8List?> Function()? openImage,
    Uint8List? icon,
  }) {
    saved = [];
    stored = [];
    return FileInfoBloc(
      path: "/music/a.wav",
      api: FileInfoApi(
        read: (_) async => tags,
        readPictures: (_) async => pictures,
        readBook: (_) async => null,
        readVideo: (_) async => null,
        downloadBookImage: ({required artist, required album}) async => null,
        save: (path, changes, {pictures, id3}) async {
          await failSave?.call();
          saved.add(changes);
        },
        openImage: openImage ?? () async => null,
        downloadImage: ({required artist, required album}) async => download,
        makeFileIcon: (cover) async => icon,
        storeImage: (path, bytes) async {
          stored.add(path);
          return true;
        },
      ),
    );
  }

  /// The state once [done] holds.
  Future<FileInfoState> until(
    FileInfoBloc bloc,
    bool Function(FileInfoState state) done,
  ) => bloc.stream.firstWhere(done);

  test("reads the tags and the pictures when started", () async {
    final bloc = make(pictures: FilePictures([_front(png)], editable: true))
      ..add(const FileInfoStarted());
    final state = await until(
      bloc,
      (s) => s.tags != null && s.filePictures != null,
    );
    expect(state.tags, tags);
    expect(state.pictures, hasLength(1));
    expect(state.selectedPicture, 0);
    await bloc.close();
  });

  test("an unreadable file is said, not thrown", () async {
    final bloc = FileInfoBloc(
      path: "/gone.wav",
      api: FileInfoApi(
        read: (_) async => throw const FormatException("no such file"),
        readPictures: (_) async => throw const FormatException("no such file"),
        readBook: (_) async => null,
        readVideo: (_) async => null,
        downloadBookImage: ({required artist, required album}) async => null,
        save: (path, changes, {pictures, id3}) async {},
        openImage: () async => null,
        downloadImage: ({required artist, required album}) async => null,
        makeFileIcon: (cover) async => null,
      ),
    )..add(const FileInfoStarted());
    final state = await until(
      bloc,
      (s) => s.tags != null && s.filePictures != null,
    );
    expect(state.tags!.error?.english, contains("no such file"));
    expect(state.filePictures!.error?.english, contains("no such file"));
    await bloc.close();
  });

  test("OK with nothing changed closes without writing", () async {
    final bloc = make()
      ..add(const FileInfoStarted())
      ..add(const FileInfoSaveRequested(changes: {}));
    await until(bloc, (s) => s.saved);
    expect(saved, isEmpty);
    await bloc.close();
  });

  test(
    "a failed save is kept for the dialog to show, and can be retried",
    () async {
      var failing = true;
      final bloc = make(
        failSave: () async {
          if (failing) throw const TagWriteException("disk is read-only");
        },
      )..add(const FileInfoSaveRequested(changes: {TagField.title: "New"}));
      var state = await until(bloc, (s) => s.saveError != null);
      expect(state.saveError, const TagFailure.text("disk is read-only"));
      expect(state.saving, isFalse);
      expect(state.saved, isFalse);

      failing = false;
      bloc.add(const FileInfoSaveRequested(changes: {TagField.title: "New"}));
      state = await until(bloc, (s) => s.saved);
      expect(state.saveError, isNull);
      expect(saved, [
        {TagField.title: "New"},
      ]);
      await bloc.close();
    },
  );

  test(
    "a file that can't hold pictures keeps a download in the database",
    () async {
      final bloc =
          make(
              pictures: const FilePictures([], editable: false),
              download: png,
            )
            ..add(const FileInfoStarted())
            ..add(
              const FileInfoPictureDownloadRequested(
                artist: "Band",
                album: "Album",
              ),
            );
      final state = await until(bloc, (s) => s.storedInDatabase);
      expect(stored, ["/music/a.wav"]);
      expect(state.picturesChanged, isFalse);
      await bloc.close();
    },
  );

  test("a download needs an artist and an album", () async {
    final bloc = make()
      ..add(
        const FileInfoPictureDownloadRequested(artist: "", album: "Album"),
      );
    final state = await until(bloc, (s) => s.noDownload);
    expect(state.downloading, isFalse);
    await bloc.close();
  });

  test("a file that keeps no picture types gets no file icon", () async {
    final bloc = make(
      pictures: const FilePictures(
        [],
        editable: true,
        keepsTypes: false,
      ),
      openImage: () async => png,
      icon: png,
    )..add(const FileInfoStarted());
    await until(bloc, (s) => s.filePictures != null);
    bloc.add(const FileInfoPictureLoadRequested(replaceSelected: false));
    await until(bloc, (s) => s.picturesChanged);
    await bloc.close();
    expect(bloc.state.pictures.map((p) => p.type), [ArtworkType.frontCover]);
  });

  test("a picked file that is no image is refused", () async {
    final bloc = make(openImage: () async => Uint8List.fromList([1, 2, 3]))
      ..add(const FileInfoStarted())
      ..add(const FileInfoPictureLoadRequested(replaceSelected: false));
    final state = await until(bloc, (s) => s.notAnImage);
    expect(state.pictures, isEmpty);
    expect(state.picturesChanged, isFalse);
    await bloc.close();
  });
}

EmbeddedPicture _front(Uint8List data) => EmbeddedPicture(
  type: ArtworkType.frontCover,
  mimeType: "image/png",
  data: data,
);
