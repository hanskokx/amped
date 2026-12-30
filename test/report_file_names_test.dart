import "package:amped/src/app/file_actions.dart";
import "package:amped/src/mobile/mobile_files.dart";
import "package:amped/src/player/cover_files.dart";
import "package:amped/src/player/subtitle_files.dart";
import "package:amped_backup/amped_backup.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a bug report knows the name of every file the app opens", () {
    final extensions = {
      ...FileActions.openableExtensions,
      ...MediaFiles.audioExtensions,
      ...MediaFiles.decodedExtensions,
      ...MediaFiles.systemAudioExtensions,
      ...MediaFiles.videoExtensions,
      ...MediaFiles.listExtensions,
      ...SourceLocation.videoEngineExtensions,
      ...handheldExtensions,
      ...coverFileExtensions,
      ...SubtitleFiles.extensions.map((suffix) => suffix.substring(1)),
      for (final type in SkinFileType.values)
        for (final suffix in [type.suffix, ...type.aliases])
          suffix.substring(1),
      backupExtension,
      // Named only where a dialog lists them.
      ...["ampskin", "ampvis", "eqf", "q1", "json", "opml", "ttf", "otf"],
    };
    for (final extension in extensions) {
      expect(
        ReportRedactor().text("could not read Secret Album.$extension"),
        "could not read <file 1>.${extension.split(".").last}",
      );
    }
  });

  test("a bug report knows the name of files the app does not open", () {
    const others = [
      ...["ac3", "dts", "amr", "caf", "aifc", "mp1", "mpa", "weba", "mts"],
      ...["divx", "f4v", "umx", "mtm", "stm", "ass", "ssa"],
    ];
    for (final extension in others) {
      expect(
        ReportRedactor().text("could not read Secret Album.$extension"),
        "could not read <file 1>.$extension",
      );
    }
  });
}
