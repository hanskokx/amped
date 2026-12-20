/// A station of the Shoutcast directory, as its listing gives it.
class ShoutcastStation {
  const ShoutcastStation({
    required this.id,
    required this.name,
    this.genre = "",
    this.mimeType = "",
    this.bitrate = 0,
    this.listeners = 0,
    this.logo,
    this.nowPlaying = "",
  });

  /// Reads a station saved by [toJson], or null when [json] is not one.
  static ShoutcastStation? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json["id"];
    final name = json["name"];
    if (id is! int || name is! String) return null;
    return ShoutcastStation(
      id: id,
      name: name,
      genre: json["genre"] is String ? json["genre"] as String : "",
      mimeType: json["mimeType"] is String ? json["mimeType"] as String : "",
      bitrate: json["bitrate"] is int ? json["bitrate"] as int : 0,
      logo: json["logo"] is String ? json["logo"] as String : null,
    );
  }

  /// The directory's number for the station.
  final int id;

  final String name;

  final String genre;

  /// The stream's media type, such as `audio/mpeg`.
  final String mimeType;

  /// The stream's bitrate in kilobits per second; 0 when unknown.
  final int bitrate;

  /// How many people were listening when the list was fetched.
  final int listeners;

  /// The address of the station's picture, if it has one.
  final String? logo;

  /// The track the directory says is playing; empty when it says nothing.
  final String nowPlaying;

  /// The name of the stream's format, such as MP3 or AAC; empty when unknown.
  String get codec {
    final type = mimeType.toLowerCase();
    if (type.isEmpty) return "";
    if (type.contains("mpeg")) return "MP3";
    if (type.contains("aac")) return "AAC";
    final slash = type.indexOf("/");
    return (slash < 0 ? type : type.substring(slash + 1)).toUpperCase();
  }

  /// The playlist file that tunes in to the station; it names the stream.
  Uri get tuneInUrl =>
      Uri.https("yp.shoutcast.com", "/sbin/tunein-station.pls", {
        "id": "$id",
      });

  /// What is kept of the station as a favorite. The listener count and the
  /// track are left out: they would be stale on the next visit.
  Map<String, Object?> toJson() => {
    "id": id,
    "name": name,
    "genre": genre,
    "mimeType": mimeType,
    "bitrate": bitrate,
    "logo": logo,
  };

  @override
  bool operator ==(Object other) => other is ShoutcastStation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
