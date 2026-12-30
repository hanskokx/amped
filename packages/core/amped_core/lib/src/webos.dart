/// Whether this is a webOS build, where `Platform.isLinux` is also true.
/// `flutter_webos_ce` sets the flag when it compiles the app.
const bool kIsWebOS = bool.fromEnvironment("FLUTTER_WEBOS");
