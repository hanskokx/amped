/// Optical discs in the drive: what is inserted, what an audio disc's table
/// of contents says, the raw audio of its tracks and what a video DVD holds.
/// Every kind of disc is an [InsertedDisc].
library;

export "src/aiff_track.dart";
export "src/audio_toc.dart";
export "src/cd_drive.dart";
export "src/cd_text.dart";
export "src/disc_audio_reader.dart";
export "src/disc_monitor.dart";
export "src/dvd_mounts.dart";
export "src/dvd_reader.dart";
export "src/inserted_disc.dart";
export "src/linux_cd.dart";
export "src/mac_disc_monitor.dart";
export "src/pcm_audio.dart";
export "src/video_disc_monitor.dart";
export "src/video_dvd.dart";
export "src/windows_cd.dart";
