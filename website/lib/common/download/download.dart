import "package:amped_website/common/download/package_format.dart";
import "package:amped_website/common/links.dart";
import "package:amped_website/common/platform/arch.dart";
import "package:amped_website/common/platform/os.dart";
import "package:jaspr/jaspr.dart";

/// A single downloadable file from the release.
class Download {
  final String name;
  final Uri url;
  final int size;
  final String sha256;

  /// `null` for the source tarball, which isn't tied to a platform.
  final Os? os;

  /// `null` means "universal" (or not applicable), so it matches any [Arch].
  final Arch? arch;

  final PackageFormat format;

  const Download({
    required this.name,
    required this.url,
    required this.size,
    required this.sha256,
    required this.os,
    required this.arch,
    required this.format,
  });

  /// The webOS build, listed in the webOS App Museum rather than attached to a
  /// release. It is at [webOsVersion], which the releases here may be ahead of.
  static final Download webOs = Download(
    name: "webOS App Museum",
    url: Uri.parse(Links.webOsMuseum),
    size: 0,
    sha256: "",
    os: Os.webos,
    arch: null,
    format: PackageFormat.museum,
  );

  static const String webOsVersion = "0.9.0";

  bool get isUniversal => arch == null;
  bool get isSource => format == PackageFormat.source;

  String get humanSize {
    const units = ["B", "KB", "MB", "GB"];
    double s = size.toDouble();
    int i = 0;
    while (s >= 1024 && i < units.length - 1) {
      s /= 1024;
      i++;
    }
    return "${s.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}";
  }

  /// Returns null for files we don't recognize (checksums, etc.).
  static Download? tryParse(Map<String, dynamic> json) {
    final String name = json["name"] as String;
    final String lower = name.toLowerCase();

    final PackageFormat? format = _format(lower);
    if (format == null) return null;

    return Download(
      name: name,
      url: Uri.parse(json["url"] as String),
      size: (json["size"] as num).toInt(),
      sha256: json["sha256"] as String,
      format: format,
      os: _os(lower, format),
      arch: _arch(lower),
    );
  }

  static PackageFormat? _format(String n) {
    if (n.endsWith(".tar.gz") && n.contains("source")) return PackageFormat.source;
    if (n.endsWith(".exe")) return PackageFormat.exe;
    if (n.endsWith(".dmg")) return PackageFormat.dmg;
    if (n.endsWith(".ipa")) return PackageFormat.ipa;
    if (n.endsWith(".apk")) return PackageFormat.apk;
    if (n.endsWith(".appimage")) return PackageFormat.appImage;
    if (n.endsWith(".deb")) return PackageFormat.deb;
    if (n.endsWith(".rpm")) return PackageFormat.rpm;
    if (n.endsWith(".flatpak")) return PackageFormat.flatpak;
    return null;
  }

  static Os? _os(String n, PackageFormat f) => switch (f) {
    PackageFormat.exe => Os.windows,
    PackageFormat.dmg => Os.macos,
    PackageFormat.ipa => Os.ios,
    PackageFormat.apk => Os.android,
    PackageFormat.appImage || PackageFormat.deb || PackageFormat.rpm || PackageFormat.flatpak => Os.linux,
    PackageFormat.museum => Os.webos,
    PackageFormat.source => null,
  };

  /// Returns null when the file is universal / not arch-specific.
  static Arch? _arch(String n) {
    Arch? arch;
    if (n.contains("universal") || n.contains("source")) arch = null;
    if (RegExp(r"(x86_64|x64|amd64)").hasMatch(n)) arch = Arch.x86_64;
    // Files use both "aarch64" (Linux) and "arm64" (Windows/macOS/iOS/deb).
    // They're the same architecture, so both map to Arch.arm64 here.
    if (RegExp(r"(aarch64|arm64)").hasMatch(n)) arch = Arch.ARM64;

    return arch;
  }

  @encoder
  Map<String, Object?> toJson() => {
    "name": name,
    "url": url.toString(),
    "size": size,
    "sha256": sha256,
    "os": os?.name,
    "arch": arch?.name,
    "format": format.toJson(),
  };

  // Jaspr's @decoder needs a static method.
  @decoder
  // ignore: prefer_constructors_over_static_methods
  static Download fromJson(Map<String, Object?> json) => Download(
    name: json["name"] as String,
    url: Uri.parse(json["url"] as String),
    size: (json["size"] as num).toInt(),
    sha256: json["sha256"] as String,
    os: (json["os"] as String?) != null ? Os.values.byName(json["os"] as String) : null,
    arch: (json["arch"] as String?) != null ? Arch.values.byName(json["arch"] as String) : null,
    format: PackageFormat.fromJson(json["format"] as String),
  );
}
