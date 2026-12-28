import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

/// A video picked on Android is named after the `#` of its address.
void main() {
  const location = "content://media/document/video%3A42#My%20Trip.mkv";

  test("is a video", () {
    expect(Playlist.isVideo(location), isTrue);
  });

  test("is titled by its file name", () {
    expect(PlaylistEntry(location).title, "My Trip");
  });

  test("keeps another address as its title", () {
    const other = "content://media/document/video%3A42";
    expect(PlaylistEntry(other).title, other);
    const stream = "http://a.example/x#y.mp4";
    expect(PlaylistEntry(stream).title, stream);
  });
}
