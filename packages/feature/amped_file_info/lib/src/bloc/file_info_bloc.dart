import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_tags/amped_tags.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/file_info_api.dart";

part "file_info_event.dart";
part "file_info_state.dart";
part "file_info_bloc.mapper.dart";

/// The File Info dialog's data: what was read from the file, the pictures as
/// edited, and the progress of downloads and of saving. The text in the
/// fields stays in the screen's controllers; OK hands it over.
class FileInfoBloc extends Bloc<FileInfoEvent, FileInfoState> {
  FileInfoBloc({required this.path, required this.api})
    : super(const FileInfoState()) {
    on<FileInfoStarted>(_onStarted);
    on<FileInfoPictureLoadRequested>(_onPictureLoad);
    on<FileInfoPictureDownloadRequested>(_onPictureDownload);
    on<FileInfoPictureSelected>(
      (event, emit) => emit(state.copyWith(selectedPicture: event.index)),
    );
    on<FileInfoPictureTypeChanged>(
      (event, emit) => emit(state.copyWith(newPictureType: event.type)),
    );
    on<FileInfoPictureDeleted>(_onPictureDeleted);
    on<FileInfoPictureExported>(_onPictureExported);
    on<FileInfoLookupApplied>(
      (event, emit) => emit(state.copyWith(lookupApplied: true)),
    );
    on<FileInfoSaveRequested>(_onSave);
  }

  final String path;
  final FileInfoApi api;

  Future<void> _onStarted(
    FileInfoStarted event,
    Emitter<FileInfoState> emit,
  ) async {
    await Future.wait([_readTags(emit), _readPictures(emit)]);
  }

  /// What a failed call says: the tag writer's own wording of what it found,
  /// or the system's words.
  static TagFailure _failure(AppError error) => switch (error.cause) {
    final Object cause => tagFailureOf(cause),
    null => TagFailure.text(error.message),
  };

  Future<void> _readTags(Emitter<FileInfoState> emit) async {
    // Together, so the dialog never shows music fields for a book or a video.
    final (result, book, video) = await (
      api.tags(path),
      api.book(path),
      api.video(path),
    ).wait;
    if (book.isFailure) _warn("Could not read the audiobook", book.error);
    if (video.isFailure) _warn("Could not read the video", video.error);
    final shown = video.isSuccess ? video.value : null;
    if (emit.isDone) return;
    emit(
      state.copyWith(
        // A file with a picture is shown as a video, whatever its tags say.
        book: shown == null && book.isSuccess ? book.value : null,
        video: shown,
        tags: result.isSuccess
            ? result.value
            : FileTags.unreadable(TagFormat.unknown, _failure(result.error)),
      ),
    );
  }

  Future<void> _readPictures(Emitter<FileInfoState> emit) async {
    final result = await api.pictures(path);
    if (emit.isDone) return;
    final pictures = result.isSuccess
        ? result.value
        : FilePictures.unreadable(_failure(result.error));
    emit(
      state.copyWith(
        filePictures: pictures,
        pictures: pictures.pictures,
        selectedPicture: pictures.pictures.isEmpty
            ? null
            : pictures.pictures.indexOf(pictures.cover!),
      ),
    );
  }

  Future<void> _onPictureLoad(
    FileInfoPictureLoadRequested event,
    Emitter<FileInfoState> emit,
  ) async {
    final picked = await api.pickImage();
    if (picked.isFailure) {
      _warn("Could not load the image", picked.error);
      return;
    }
    final data = picked.value;
    if (data == null || emit.isDone) return;
    await _applyPicture(data, emit, replaceSelected: event.replaceSelected);
  }

  Future<void> _onPictureDownload(
    FileInfoPictureDownloadRequested event,
    Emitter<FileInfoState> emit,
  ) async {
    if (event.artist.isEmpty || event.album.isEmpty) {
      emit(state.copyWith(noDownload: true));
      return;
    }
    emit(state.copyWith(downloading: true, noDownload: false));
    final downloaded = event.audiobook
        ? await api.downloadBookCover(author: event.artist, book: event.album)
        : await api.downloadCover(artist: event.artist, album: event.album);
    if (downloaded.isFailure) {
      _warn("Could not download the artwork", downloaded.error);
    }
    if (emit.isDone) return;
    final data = downloaded.isSuccess ? downloaded.value : null;
    emit(state.copyWith(downloading: false));
    if (data == null) {
      emit(state.copyWith(noDownload: true));
      return;
    }
    if (state.canEditPictures) {
      await _applyPicture(data, emit, replaceSelected: false);
      return;
    }
    // The file can't hold it: kept in the database, now rather than on OK.
    final storing = await api.storeCover(path, data);
    final stored = storing.isSuccess && storing.value;
    if (emit.isDone) return;
    emit(state.copyWith(noDownload: !stored, storedInDatabase: stored));
  }

  Future<void> _applyPicture(
    Uint8List data,
    Emitter<FileInfoState> emit, {
    required bool replaceSelected,
  }) async {
    final mime = sniffImageMime(data);
    if (mime == null) {
      emit(state.copyWith(notAnImage: true));
      return;
    }
    final pictures = [...state.pictures];
    var selected = state.selectedPicture;
    if (replaceSelected && selected != null) {
      final old = pictures[selected];
      pictures[selected] = EmbeddedPicture(
        type: old.type,
        mimeType: mime,
        description: old.description,
        data: data,
      );
    } else {
      final picture = EmbeddedPicture(
        type: state.newPictureType,
        mimeType: mime,
        data: data,
      );
      final same = pictures.indexWhere((p) => p.type == state.newPictureType);
      if (same < 0) {
        pictures.add(picture);
        selected = pictures.length - 1;
      } else {
        pictures[same] = picture;
        selected = same;
      }
    }
    emit(
      state.copyWith(
        notAnImage: false,
        pictures: pictures,
        picturesChanged: true,
        selectedPicture: selected,
      ),
    );
    // A file that keeps no types would show the icon as a second cover.
    if (pictures[selected].type == ArtworkType.frontCover &&
        (state.filePictures?.keepsTypes ?? true)) {
      await _addFileIcon(data, emit);
    }
  }

  /// Sets the file icon to [cover] (scaled down), replacing any there is.
  Future<void> _addFileIcon(
    Uint8List cover,
    Emitter<FileInfoState> emit,
  ) async {
    final made = await api.fileIcon(cover);
    if (made.isFailure) {
      _warn("Could not make the file icon", made.error);
      return;
    }
    final icon = made.value;
    if (icon == null || emit.isDone) return;
    final picture = EmbeddedPicture(
      type: ArtworkType.fileIcon,
      mimeType: "image/png",
      data: icon,
    );
    final pictures = [...state.pictures];
    final old = pictures.indexWhere((p) => p.type == ArtworkType.fileIcon);
    if (old < 0) {
      pictures.add(picture);
    } else {
      pictures[old] = picture;
    }
    emit(state.copyWith(pictures: pictures, picturesChanged: true));
  }

  void _onPictureDeleted(
    FileInfoPictureDeleted event,
    Emitter<FileInfoState> emit,
  ) {
    final selected = state.selectedPicture;
    if (selected == null) return;
    final pictures = [...state.pictures]..removeAt(selected);
    emit(
      state.copyWith(
        pictures: pictures,
        picturesChanged: true,
        notAnImage: false,
        selectedPicture: pictures.isEmpty
            ? null
            : selected.clamp(0, pictures.length - 1),
      ),
    );
  }

  Future<void> _onPictureExported(
    FileInfoPictureExported event,
    Emitter<FileInfoState> emit,
  ) async {
    final selected = state.selectedPicture;
    if (selected == null) return;
    final result = await api.exportPicture(state.pictures[selected]);
    if (result.isFailure) _warn("Could not save the image", result.error);
  }

  Future<void> _onSave(
    FileInfoSaveRequested event,
    Emitter<FileInfoState> emit,
  ) async {
    final pictures = state.picturesChanged ? state.pictures : null;
    if (event.changes.isEmpty && pictures == null && event.id3 == null) {
      emit(state.copyWith(saved: true));
      return;
    }
    emit(state.copyWith(saving: true, saveError: null));
    final saved = await api.save(
      path,
      event.changes,
      pictures: pictures,
      id3: event.id3,
    );
    if (emit.isDone) return;
    if (saved.isFailure) {
      emit(
        state.copyWith(saving: false, saveError: _failure(saved.error)),
      );
      return;
    }
    emit(state.copyWith(saving: false, saved: true));
  }

  void _warn(String message, AppError error) => Arcane.log(
    message,
    metadata: {"error": error.message},
    level: Level.warning,
    module: "FileInfoBloc",
  );
}
