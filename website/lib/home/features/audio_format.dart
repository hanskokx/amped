import "package:amped_website/common/components/chips.dart";

/// The kinds of audio file and playlist Amped can play on computers; not every one
/// plays on every system, as the section below them says.
enum AudioFormat implements ChipLabel {
  mp3("MP3"),
  flac("FLAC"),
  oggVorbis("Ogg Vorbis"),
  opus("Opus"),
  wav("WAV"),
  speex("Speex"),
  oggFlac("Ogg FLAC"),
  monkeysAudio("Monkey's Audio"),
  musepack("Musepack"),
  wavPack("WavPack"),
  tta("TTA"),
  tak("TAK"),
  m3u("M3U"),
  pls("PLS");

  const AudioFormat(this.label);

  @override
  final String label;
}
