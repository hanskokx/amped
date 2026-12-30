import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";

/// When one track may cross over into the next.
abstract final class CrossfadeRule {
  /// How long the end of one track and the start of the next overlap when
  /// crossfading.
  static const Duration length = Duration(seconds: 5);

  /// Whether a [total] long track that is [elapsed] along has come to its last
  /// [length]. One shorter than two crossfades never has.
  static bool isDue({required Duration elapsed, required Duration total}) =>
      total >= length * 2 && elapsed >= total - length;

  /// Whether the track at [location] can fade in. One that the video engine
  /// plays cannot: its sound does not pass through SoLoud. A share's AAC is
  /// told apart like any file's, not like a media server's.
  static bool canFadeInto(String location) =>
      !Playlist.isVideo(location) &&
      (SourceLocation.isShare(location) ||
          !SourceLocation.playsInVideoEngine(location)) &&
      !Playlist.playsInVideoEngine(location);
}
