/// Codec for the `Load` message and its `MediaItem` payload.
///
/// `Load` carries a single `MediaSource` union; only the `Single` variant (a
/// bare [FcastMediaItem]) is modeled here — queues are out of scope because
/// [CastMedia] is single-item. Field slots follow `fcast.fbs`: `MediaItem`
/// has eleven vtable slots because its `metadata` union occupies slots 8 and 9
/// and `extra_metadata` shifts to slot 10.
library;

import "package:flat_buffers/flat_buffers.dart" as fb;

import "fcast_codec.dart";
import "fcast_schema.dart";

/// The `MediaSource.Single` union type id.
const int _mediaSourceSingle = 1;

/// Writes a [FcastMediaItem] table and returns its offset.
///
/// Strings are written before [fb.Builder.startTable] because `writeString`
/// asserts it is not inside a vtable; the `Time` struct is written inline via
/// `addStruct`.
int writeFcastMediaItem(fb.Builder b, FcastMediaItem item) {
  final container = b.writeString(item.container);
  final sourceUrl = b.writeString(item.sourceUrl);
  final title = item.title == null ? null : b.writeString(item.title!);
  final thumbnail =
      item.thumbnailUrl == null ? null : b.writeString(item.thumbnailUrl!);
  b.startTable(11);
  b.addOffset(0, container);
  b.addOffset(1, sourceUrl);
  if (item.startTime != null) {
    b.addStruct(2, writeFcastTime(b, item.startTime!));
  }
  if (item.volume != null) {
    b.addFloat32(3, item.volume!);
  }
  if (item.speed != null) {
    b.addFloat32(4, item.speed!);
  }
  if (title != null) {
    b.addOffset(6, title);
  }
  if (thumbnail != null) {
    b.addOffset(7, thumbnail);
  }
  return b.endTable();
}

/// Reads a [FcastMediaItem] table at [offset], or null when a required field
/// (`container` or `source_url`) is missing.
FcastMediaItem? readFcastMediaItem(fb.BufferContext bc, int offset) {
  final container = const fb.StringReader().vTableGetNullable(bc, offset, 4);
  final sourceUrl = const fb.StringReader().vTableGetNullable(bc, offset, 6);
  if (container == null || sourceUrl == null) {
    return null;
  }
  return FcastMediaItem(
    container: container,
    sourceUrl: sourceUrl,
    startTime: readFcastTime(bc, offset, 8),
    volume: const fb.Float32Reader().vTableGetNullable(bc, offset, 10),
    speed: const fb.Float32Reader().vTableGetNullable(bc, offset, 12),
    title: const fb.StringReader().vTableGetNullable(bc, offset, 16),
    thumbnailUrl: const fb.StringReader().vTableGetNullable(bc, offset, 18),
  );
}

/// Writes a `Load` message wrapping a single media item and returns its
/// offset.
int writeFcastLoad(fb.Builder b, FcastLoadMessage message) {
  final item = writeFcastMediaItem(b, message.mediaItem);
  b.startTable(2);
  b.addUint8(0, _mediaSourceSingle);
  b.addOffset(1, item);
  return b.endTable();
}

/// Reads a `Load` message at [offset], or null when the source is absent or is
/// not a single media item (e.g. a queue, which is not modeled).
FcastLoadMessage? readFcastLoad(fb.BufferContext bc, int offset) {
  final sourceType = const fb.Uint8Reader().vTableGetNullable(bc, offset, 4);
  final source = readFcastTableOffset(bc, offset, 6);
  if (sourceType != _mediaSourceSingle || source == null) {
    return null;
  }
  final item = readFcastMediaItem(bc, source);
  return item == null ? null : FcastLoadMessage(item);
}
