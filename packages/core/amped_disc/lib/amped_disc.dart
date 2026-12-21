/// Optical discs in the drive: what is inserted, what an audio disc's table
/// of contents says and the raw audio of its tracks. Other kinds of disc
/// read the same [InsertedDisc]s.
library;

export "src/aiff_track.dart";
export "src/audio_toc.dart";
export "src/cd_drive.dart";
export "src/cd_text.dart";
export "src/disc_audio_reader.dart";
export "src/disc_monitor.dart";
export "src/inserted_disc.dart";
export "src/linux_cd.dart";
export "src/mac_disc_monitor.dart";
export "src/pcm_audio.dart";
export "src/windows_cd.dart";
