import "package:jaspr/jaspr.dart";

enum PackageFormat {
  exe("Installer (.exe)"),
  dmg("Disk image (.dmg)"),
  ipa("IPA (.ipa)"),
  apk("APK (.apk)"),
  appImage("AppImage"),
  deb(".deb"),
  rpm(".rpm"),
  flatpak("Flatpak"),
  museum("webOS App Museum"),
  source("Source code (.tar.gz)");

  final String label;
  const PackageFormat(this.label);

  @encoder
  String toJson() => name;

  @decoder
  static PackageFormat fromJson(String value) => PackageFormat.values.byName(value);
}
