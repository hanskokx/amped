import "dart:io";

import "package:amped_tags/amped_tags.dart";

/// Which files Amped plays, and how to tell: by extension.
abstract final class MediaFiles {
  /// The file extensions that can be played (the formats SoLoud decodes).
  static const Set<String> audioExtensions = {
    "mp3",
    "wav",
    "ogg",
    "oga",
    "opus",
    "flac",
  };

  /// Audio formats SoLoud cannot decode, played by decoding them with
  /// media_kit first (see [needsDecoder]): Ogg Speex, Monkey's Audio,
  /// Musepack, WavPack, TTA, TAK and OptimFROG. Ogg FLAC shares `.oga` and
  /// `.ogg` with Vorbis and Opus, so it is told apart by content.
  static const Set<String> decodedExtensions = {
    "spx",
    "ape",
    "mac",
    "mpc",
    "mp+",
    "mpp",
    "wv",
    "tta",
    "tak",
    "ofr",
  };

  /// The video file extensions that can be played: the sound through
  /// SoLoud, the picture in the Video window (the original's in_nsv,
  /// in_dshow, in_avi, in_mkv, in_mp4 and in_flv types, and today's).
  static const Set<String> videoExtensions = {
    "avi",
    "mpg",
    "mpeg",
    "m2v",
    "mp4",
    "m4v",
    "mkv",
    "webm",
    "mov",
    "wmv",
    "asf",
    "flv",
    "nsv",
    "ogv",
    "3gp",
    "ts",
  };

  /// Playlist file extensions that can be loaded.
  static const Set<String> listExtensions = {"m3u", "m3u8", "pls"};

  static String extensionOf(String path) {
    final name = path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf(".");
    return dot < 0 ? "" : name.substring(dot + 1).toLowerCase();
  }

  /// AAC, mostly in an MP4 container: songs and audiobooks. A phone's
  /// SoLoud plays these through the system's decoders; on a computer
  /// media_kit plays them (see [needsDecoder] and [playsInVideoEngine]).
  static const Set<String> systemAudioExtensions = {"m4a", "m4b", "aac"};

  /// Whether SoLoud plays [systemAudioExtensions] itself: on a phone or
  /// tablet.
  static bool soLoudPlaysSystemAudio = Platform.isAndroid || Platform.isIOS;

  /// The size above which an `.m4a` or `.aac` file is not decoded to disk
  /// but played by the video engine: about half an hour at 128 kbps.
  static const int longSystemAudioBytes = 30 * 1024 * 1024;

  static bool isAudio(String path) {
    final extension = extensionOf(path);
    return audioExtensions.contains(extension) ||
        decodedExtensions.contains(extension) ||
        systemAudioExtensions.contains(extension);
  }

  /// Whether the video engine plays the audio at [path] from the file, with
  /// no picture: a computer's audiobooks (`.m4b`) and other AAC longer than
  /// [longSystemAudioBytes], whose decoded sound would fill the disk.
  static bool playsInVideoEngine(String path) {
    if (soLoudPlaysSystemAudio) return false;
    final extension = extensionOf(path);
    if (!systemAudioExtensions.contains(extension)) return false;
    if (extension == "m4b") return true;
    try {
      return File(path).lengthSync() > longSystemAudioBytes;
    } on FileSystemException {
      return false;
    }
  }

  /// Whether [path] is a sound SoLoud cannot decode, so media_kit decodes
  /// it first: by extension, or for `.ogg` and `.oga` by content (Ogg
  /// Speex and Ogg FLAC; Vorbis and Opus stay with SoLoud). A computer
  /// decodes [systemAudioExtensions] too, except what [playsInVideoEngine].
  static bool needsDecoder(String path) {
    final extension = extensionOf(path);
    if (decodedExtensions.contains(extension)) return true;
    if (systemAudioExtensions.contains(extension)) {
      return !soLoudPlaysSystemAudio && !playsInVideoEngine(path);
    }
    if (extension != "ogg" && extension != "oga") return false;
    return switch (detectFormat(path)) {
      TagFormat.oggSpeex || TagFormat.oggFlac => true,
      _ => false,
    };
  }

  static bool isVideo(String path) =>
      videoExtensions.contains(extensionOf(path));

  /// Whether [path] is a file the playlist takes: sound or video.
  static bool isPlayable(String path) => isAudio(path) || isVideo(path);

  static bool isList(String path) => listExtensions.contains(extensionOf(path));
}
