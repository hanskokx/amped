/// What a watched folder holds, which decides the files taken from it and
/// where the Media Library lists them.
enum FolderKind {
  /// Nothing said: music and videos, each in its own place.
  mixed,
  music,
  movies,
  shows,
  videos,
  audiobooks,
  podcasts;

  /// Whether the folder's audio files are taken.
  bool get takesAudio => this != movies && this != shows && this != videos;

  /// Whether the folder's audio is music.
  bool get isMusic => this == mixed || this == music;

  /// Whether the folder's video files are taken.
  bool get takesVideo =>
      this == mixed || this == movies || this == shows || this == videos;
}
