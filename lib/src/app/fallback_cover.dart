import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart";

/// The picture shown elsewhere (a cast device, an AirPlay receiver) for what
/// has no cover of its own; null when it can't be read.
Future<Uint8List?> readFallbackCover() async {
  try {
    final data = await rootBundle.load("assets/icons/fallback_cover.png");
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } on Object catch (error) {
    Arcane.log(
      "Could not read the fallback cover",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "FallbackCover",
    );
    return null;
  }
}
