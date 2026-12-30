import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "archive_skin_library.dart";

/// The Internet Archive's skin collections, with every call's outcome as a
/// `Result`.
class SkinArchiveApi {
  SkinArchiveApi(this._library);

  final ArchiveSkinLibrary _library;

  /// Skins of [kind] matching [query], or all of them when blank, in the order
  /// [sort], starting at the skin with index [offset].
  Future<Result<ArchiveSkinPage, AppError>> browse({
    required String query,
    required SkinSort sort,
    required SkinKind kind,
    required int offset,
  }) => Guard.run(
    () => _library.browse(
      query: query,
      sort: sort,
      kind: kind,
      offset: offset,
    ),
    map: _mapException,
    module: "SkinArchiveApi",
    method: "browse",
  );

  /// Whether the internet answers at all.
  Future<bool> isOnline() => _library.isOnline();

  /// The skin's archive.
  Future<Result<Uint8List, AppError>> download(ArchiveSkin skin) => Guard.run(
    () => _library.download(skin),
    map: _mapException,
    module: "SkinArchiveApi",
    method: "download",
    metadata: {"url": Redaction.redact("${skin.pageUrl}"), "skin": skin.name},
  );

  /// A picture of [skin]. This throws when there is none, for an image
  /// loader to show its placeholder.
  Future<Uint8List> screenshot(ArchiveSkin skin) => _library.screenshot(skin);

  static AppError? _mapException(Exception exception) =>
      exception is ArchiveLibraryException
      ? NetworkError(exception.message, cause: exception)
      : null;
}
