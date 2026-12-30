import "dart:convert";

import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/download/package_format.dart";
import "package:amped_website/common/platform/arch.dart";
import "package:amped_website/common/platform/os.dart";
import "package:jaspr/jaspr.dart";

class Release {
  final String version;
  final DateTime published;
  final Uri notes;
  final List<Download> downloads;

  const Release({
    required this.version,
    required this.published,
    required this.notes,
    required this.downloads,
  });

  @decoder
  factory Release.fromJson(Map<String, Object?> json) => Release(
    version: json["version"] as String,
    published: DateTime.parse(json["published"] as String),
    notes: Uri.parse(json["notes"] as String),
    downloads: [
      for (final a in (json["assets"] as List).cast<Map<String, Object?>>())
        if (Download.tryParse(a) case final Download d) d,
      Download.webOs,
    ],
  );

  factory Release.parse(String jsonString) => Release.fromJson(jsonDecode(jsonString) as Map<String, Object?>);

  Download? get source => downloads.where((d) => d.isSource).firstOrNull;

  /// Every OS that has at least one download.
  List<Os> get availableOs => [
    for (final os in Os.values)
      if (os != Os.unknown && forOs(os).isNotEmpty) os,
  ];

  /// All downloads for [os], in preferred order.
  List<Download> forOs(Os os) {
    final list = downloads.where((d) => d.os == os).toList();
    list.sort((a, b) => _priority(os, a.format).compareTo(_priority(os, b.format)));
    return list;
  }

  /// The single best download for a visitor, or null if there's no build for
  /// their OS (e.g. [Os.chromeos], [Os.unknown]).
  ///
  /// - Exact arch match wins.
  /// - Otherwise a universal build.
  /// - If [arch] is unknown (Safari/Firefox don't expose it), prefer universal,
  ///   then fall back to x86, the most common.
  Download? best(Os os, Arch arch) {
    final candidates = forOs(os);
    if (candidates.isEmpty) return null;

    final Arch? target = arch == Arch.unknown ? null : arch;

    if (target != null) {
      final exact = candidates.where((d) => d.arch == target);
      if (exact.isNotEmpty) return exact.first;
    }

    final universal = candidates.where((d) => d.isUniversal);
    if (universal.isNotEmpty) return universal.first;

    final x86 = candidates.where((d) => d.arch == Arch.x86_64);
    return x86.isNotEmpty ? x86.first : candidates.first;
  }

  /// Other downloads for [os] besides [best], for an "other options" list.
  List<Download> alternatives(Os os, Arch arch) {
    final b = best(os, arch);
    return forOs(os).where((d) => d != b).toList();
  }

  static int _priority(Os os, PackageFormat f) {
    const order = {
      Os.linux: [
        PackageFormat.appImage,
        PackageFormat.deb,
        PackageFormat.rpm,
        PackageFormat.flatpak,
      ],
    };
    final list = order[os];
    if (list == null) return 0;
    final i = list.indexOf(f);
    return i == -1 ? list.length : i;
  }

  @encoder
  Map<String, Object?> toJson() => {
    "version": version,
    "published": published.toIso8601String(),
    "notes": notes.toString(),
    "downloads": [for (final d in downloads) d.toJson()],
  };
}
