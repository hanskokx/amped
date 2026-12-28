import "package:amped_website/common/platform/badges/os/android.dart";
import "package:amped_website/common/platform/badges/os/ios.dart";
import "package:amped_website/common/platform/badges/os/linux.dart";
import "package:amped_website/common/platform/badges/os/macos.dart";
import "package:amped_website/common/platform/badges/os/webos.dart";
import "package:amped_website/common/platform/badges/os/windows.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/web.dart";

enum Os {
  windows("Windows", false, Windows()),
  macos("macOS", false, MacOS()),
  linux("Linux", false, Linux()),
  android("Android", true, Android()),
  ios("iPhone & iPad", true, IOS()),
  chromeos("ChromeOS", true, Android()),
  webos("LuneOS / Lunacy", true, WebOS()),
  unknown("Unknown", false, Component.empty());

  final bool isMobileOs;
  final String platform;
  final Component badge;

  const Os(this.platform, this.isMobileOs, this.badge);

  static Future<Os> get current async {
    if (!kIsWeb) return Os.unknown;

    final Navigator navigator = window.navigator;
    final String ua = navigator.userAgent;

    if (RegExp(r"iPhone|iPad|iPod").hasMatch(ua)) {
      return Os.ios;
    }

    if (ua.contains("Android")) {
      return Os.android;
    }

    if (ua.contains("CrOS")) {
      return Os.chromeos;
    }

    if (ua.contains("Windows")) {
      return Os.windows;
    }

    if (ua.contains("Macintosh")) {
      return navigator.maxTouchPoints > 1 ? Os.ios : Os.macos;
    }

    if (ua.contains("Linux") || ua.contains("X11")) {
      return Os.linux;
    }

    return Os.unknown;
  }

  @encoder
  String toJson() => name;

  @decoder
  static Os fromJson(String value) => Os.values.byName(value);
}
