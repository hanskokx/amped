import "dart:io";

/// A system Amped runs on. Code is handed the one it runs on instead of asking
/// `dart:io`, so a test can stand in for any of them.
enum HostPlatform {
  /// Android phones and tablets.
  android,

  /// iPhone and iPad.
  ios,

  /// macOS.
  macos,

  /// Windows.
  windows,

  /// Linux.
  linux;

  /// The system this is, by the name `dart:io` gives it. Throws on any other
  /// system, and in a web build. Only a composition root asks.
  // code-rules: allowed (this is the lookup the rest of the code is handed)
  static HostPlatform current() => values.byName(Platform.operatingSystem);

  /// Whether this is Android or iOS.
  bool get isMobile => this == android || this == ios;
}
