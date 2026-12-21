/// A station of a radio directory, as its listing gives it.
class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.genre = "",
    this.codec = "",
    this.bitrate = 0,
    this.listeners = 0,
    this.logo,
    this.nowPlaying = "",
  });

  /// Reads a station saved by [toJson], or null when [json] is not one.
  static RadioStation? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json["id"];
    final name = json["name"];
    final url = json["streamUrl"];
    if (id is! String || name is! String || url is! String) return null;
    return RadioStation(
      id: id,
      name: name,
      streamUrl: url,
      genre: json["genre"] is String ? json["genre"] as String : "",
      codec: json["codec"] is String ? json["codec"] as String : "",
      bitrate: json["bitrate"] is int ? json["bitrate"] as int : 0,
      logo: json["logo"] is String ? json["logo"] as String : null,
    );
  }

  /// Names a stream's format from its media type, such as `audio/mpeg`;
  /// empty when unknown.
  static String codecOf(String mimeType) {
    final type = mimeType.toLowerCase();
    if (type.isEmpty) return "";
    if (type.contains("mpeg")) return "MP3";
    if (type.contains("aac")) return "AAC";
    final slash = type.indexOf("/");
    return (slash < 0 ? type : type.substring(slash + 1)).toUpperCase();
  }

  /// The directory's name for the station, unique across directories.
  final String id;

  final String name;

  /// What the player is given to listen: the stream, or a playlist file that
  /// names it.
  final String streamUrl;

  final String genre;

  /// The stream's format, such as MP3 or AAC; empty when unknown.
  final String codec;

  /// The stream's bitrate in kilobits per second; 0 when unknown.
  final int bitrate;

  /// How many people were listening when the list was fetched; 0 when the
  /// directory doesn't say.
  final int listeners;

  /// The address of the station's picture, if it has one.
  final String? logo;

  /// The track the directory says is playing; empty when it says nothing.
  final String nowPlaying;

  /// What is kept of the station as a favorite. The listener count and the
  /// track are left out: they would be stale on the next visit.
  Map<String, Object?> toJson() => {
    "id": id,
    "name": name,
    "streamUrl": streamUrl,
    "genre": genre,
    "codec": codec,
    "bitrate": bitrate,
    "logo": logo,
  };

  @override
  bool operator ==(Object other) => other is RadioStation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
