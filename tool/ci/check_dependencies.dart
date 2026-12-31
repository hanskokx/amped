// Checks the architecture's dependency rules between the local packages.
//
// Run from the repository root:
//
//     dart run tool/ci/check_dependencies.dart
//
// The rules are described in docs/architecture.md:
//
// * `core` packages depend only on other `core` packages.
// * `feature` packages depend only on `core` packages, never on each other.
// * `app` packages, and the application itself, may depend on anything.
// * No package depends on the application, and there are no cycles.
//
// It also checks the folders of the application itself (lib/src): none may
// import another in a circle.
//
// Dependencies that already break a rule are listed in [knownViolations]. They
// are debt to pay down, not permission: the check fails for any new violation,
// and for a listed one that no longer exists, so the list only ever shrinks.
import "dart:io";

enum Layer { core, feature, app }

/// The layer of each package in `packages/<layer>/`. A package missing from
/// this map, or sitting in the wrong layer folder, fails the check, so a new
/// package has to be placed on purpose.
const Map<String, Layer> layers = <String, Layer>{
  // Utilities, and the domain-aware pieces everything else builds on.
  "amped_code_editor": Layer.core,
  "amped_highlight": Layer.core,
  "amped_core": Layer.core,
  "amped_device": Layer.core,
  "amped_disc": Layer.core,
  "amped_downloads": Layer.core,
  "amped_fallback_fonts": Layer.core,
  "amped_home_widget": Layer.core,
  "amped_font_builder": Layer.core,
  "amped_l10n": Layer.core,
  "amped_logging": Layer.core,
  "amped_lsp": Layer.core,
  "amped_maki": Layer.core,
  "amped_cursor": Layer.core,
  "amped_skin_project": Layer.core,
  "amped_media_source": Layer.core,
  "amped_native_fetch": Layer.core,
  "amped_preset": Layer.core,
  "amped_library": Layer.core,
  "amped_preferences": Layer.core,
  "amped_shared_ui": Layer.core,
  "amped_audiobookshelf": Layer.core,
  "amped_jellyfin": Layer.core,
  "amped_plex": Layer.core,
  "amped_podcast": Layer.core,
  "amped_soundcloud": Layer.core,
  "amped_subsonic": Layer.core,
  "amped_audacious_skin": Layer.core,
  "amped_backup": Layer.core,
  "amped_bamp_skin": Layer.core,
  "amped_classic_skin": Layer.core,
  "amped_wasabi": Layer.core,
  "amped_vis": Layer.core,
  "amped_skin": Layer.core,
  "amped_storage": Layer.core,
  "amped_tags": Layer.core,
  "amped_platform_ui": Layer.core,
  "amped_theme": Layer.core,
  "amped_tray": Layer.core,
  "amped_vis_api": Layer.core,
  "dart_cast": Layer.core,
  "file_drop": Layer.core,
  "amped_lame": Layer.core,
  "pcm_decoder": Layer.core,
  "skin_preview": Layer.core,
  "webos_video": Layer.core,
  "window_dock": Layer.core,
  // Features, and the adapters that plug into them.
  "amped_file_info": Layer.feature,
  "amped_general_preferences": Layer.feature,
  "amped_library_browser": Layer.feature,
  "amped_notifications": Layer.feature,
  "amped_playlist": Layer.feature,
  "amped_playback_preferences": Layer.feature,
  "amped_radio": Layer.feature,
  "amped_remote_sources": Layer.feature,
  "amped_skins": Layer.feature,
  "amped_system_tray": Layer.feature,
  "amped_updates": Layer.feature,
  "amped_audio_cd": Layer.feature,
  "amped_video_cast": Layer.feature,
  "amped_vis_studio": Layer.feature,
  "amped_skin_studio": Layer.feature,
  "amped_visualization": Layer.feature,
};

/// Existing dependencies that break a rule, as "package -> dependency".
const Set<String> knownViolations = <String>{
  // Skin formats build on the classic skin; they belong in core or behind it.
  // The classic skin and the Wasabi runtime draw the visualizer.
  // Audiobookshelf reuses the podcast source.
};

void main() {
  final Directory packagesDir = Directory("packages");
  if (!packagesDir.existsSync()) {
    stderr.writeln("Run this from the repository root.");
    exit(2);
  }

  final Map<String, Set<String>> dependencies = <String, Set<String>>{};
  final List<String> errors = <String>[];
  for (final FileSystemEntity entity in packagesDir.listSync()) {
    if (entity is! Directory) continue;
    if (File("${entity.path}/pubspec.yaml").existsSync()) {
      errors.add(
        "${entity.uri.pathSegments.where((String s) => s.isNotEmpty).last} "
        "sits directly in packages/; move it into packages/<layer>/ and give "
        "it a layer.",
      );
      continue;
    }
    final String folderLayer = entity.uri.pathSegments
        .where((String segment) => segment.isNotEmpty)
        .last;
    for (final FileSystemEntity package in entity.listSync()) {
      if (package is! Directory) continue;
      final File pubspec = File("${package.path}/pubspec.yaml");
      if (!pubspec.existsSync()) continue;
      final String name = package.uri.pathSegments
          .where((String segment) => segment.isNotEmpty)
          .last;
      final String? assignedLayer = layers[name]?.name;
      if (assignedLayer != null && assignedLayer != folderLayer) {
        errors.add(
          "$name sits in packages/$folderLayer/ but is assigned "
          "Layer.$assignedLayer in tool/ci/check_dependencies.dart.",
        );
      }
      dependencies[name] = localDependencies(pubspec);
    }
  }

  final Set<String> seenViolations = <String>{};

  for (final MapEntry<String, Set<String>> entry in dependencies.entries) {
    final String name = entry.key;
    final Layer? layer = layers[name];
    if (layer == null) {
      errors.add(
        "$name is not assigned a layer in tool/ci/check_dependencies.dart.",
      );
      continue;
    }
    for (final String dependency in entry.value) {
      final Layer? dependencyLayer = layers[dependency];
      if (dependencyLayer == null) {
        errors.add(
          "$name depends on $dependency, which is not in packages/ or has no "
          "layer.",
        );
        continue;
      }
      final String edge = "$name -> $dependency";
      if (!allowed(layer, dependencyLayer)) {
        if (knownViolations.contains(edge)) {
          seenViolations.add(edge);
        } else {
          errors.add(
            "$edge: a ${layer.name} package must not depend on a "
            "${dependencyLayer.name} package.",
          );
        }
      }
    }
  }

  for (final String edge in knownViolations.difference(seenViolations)) {
    errors.add(
      "$edge is listed as a known violation but no longer exists. "
      "Remove it from knownViolations.",
    );
  }

  final List<String>? cycle = findCycle(dependencies);
  if (cycle != null) errors.add("Dependency cycle: ${cycle.join(" -> ")}");

  errors.addAll(checkFolderCycles());

  for (final String name in layers.keys) {
    if (!dependencies.containsKey(name)) {
      errors.add("$name has a layer but no package in packages/.");
    }
  }

  if (errors.isNotEmpty) {
    stderr.writeln("Dependency rules broken:");
    for (final String error in errors) {
      stderr.writeln("  - $error");
    }
    exit(1);
  }

  stdout.writeln(
    "Dependency rules hold for ${dependencies.length} packages "
    "(${seenViolations.length} known violations remain).",
  );
}

bool allowed(Layer from, Layer to) => switch (from) {
  Layer.core => to == Layer.core,
  Layer.feature => to == Layer.core,
  Layer.app => true,
};

/// The names of the packages a pubspec depends on by a relative `path:` —
/// `../name` or `../../layer/name` — resolved against the pubspec's own
/// directory; in `dependencies:` only (a dev dependency does not ship).
Set<String> localDependencies(File pubspec) {
  final Set<String> found = <String>{};
  bool inDependencies = false;
  for (final String line in pubspec.readAsLinesSync()) {
    if (line.isEmpty || line.trimLeft().startsWith("#")) continue;
    if (!line.startsWith(" ")) {
      inDependencies = line.trimRight() == "dependencies:";
      continue;
    }
    if (!inDependencies) continue;
    final RegExpMatch? match = RegExp(
      r"""^\s+path:\s*["']?((?:\.\./)+[^"'\s]+)["']?\s*$""",
    ).firstMatch(line);
    if (match == null) continue;
    // The path is relative to the pubspec's directory, and the package it
    // names sits at the end of it: ../../core/amped_core names amped_core.
    found.add(
      pubspec.parent.absolute.uri.resolve(match.group(1)!).pathSegments.last,
    );
  }
  return found;
}

List<String>? findCycle(Map<String, Set<String>> graph) {
  final Set<String> done = <String>{};
  final List<String> path = <String>[];

  List<String>? visit(String node) {
    if (path.contains(node)) {
      return <String>[...path.sublist(path.indexOf(node)), node];
    }
    if (done.contains(node)) return null;
    path.add(node);
    for (final String next in graph[node] ?? const <String>{}) {
      final List<String>? cycle = visit(next);
      if (cycle != null) return cycle;
    }
    path.removeLast();
    done.add(node);
    return null;
  }

  for (final String node in graph.keys) {
    final List<String>? cycle = visit(node);
    if (cycle != null) return cycle;
  }
  return null;
}

/// Folders of lib/src that import each other in a circle, as messages.
List<String> checkFolderCycles() {
  final Directory source = Directory("lib/src");
  final Uri base = Directory("lib/src").absolute.uri;
  final Map<String, Set<String>> graph = <String, Set<String>>{};
  final RegExp directive = RegExp(
    r"""^\s*(?:import|export)\s+["']([^"']+)["']""",
    multiLine: true,
  );

  String? folderOf(Uri uri) {
    final String path = uri.toString();
    if (!path.startsWith(base.toString())) return null;
    final List<String> parts = path
        .substring(base.toString().length)
        .split("/");
    return parts.length > 1 ? parts.first : null;
  }

  for (final FileSystemEntity entity in source.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final Uri fileUri = entity.absolute.uri;
    final String? from = folderOf(fileUri);
    if (from == null) continue;
    for (final RegExpMatch match in directive.allMatches(
      entity.readAsStringSync(),
    )) {
      final String target = match.group(1)!;
      final Uri? uri = target.startsWith("package:amped/")
          ? base.resolve(target.substring("package:amped/src/".length))
          : target.startsWith("package:") || target.startsWith("dart:")
          ? null
          : fileUri.resolve(target);
      final String? to = uri == null ? null : folderOf(uri);
      if (to != null && to != from) {
        graph.putIfAbsent(from, () => <String>{}).add(to);
      }
    }
  }

  final List<Set<String>> cycles = stronglyConnected(graph)
      .where((Set<String> group) => group.length > 1)
      .toList();
  final List<String> errors = <String>[];
  for (final Set<String> group in cycles) {
    errors.add(
      "lib/src folders import each other in a circle: "
      "${(group.toList()..sort()).join(", ")}.",
    );
  }
  return errors;
}

/// The strongly connected components of [graph] (Tarjan).
List<Set<String>> stronglyConnected(Map<String, Set<String>> graph) {
  final Map<String, int> index = <String, int>{};
  final Map<String, int> low = <String, int>{};
  final List<String> stack = <String>[];
  final Set<String> onStack = <String>{};
  final List<Set<String>> groups = <Set<String>>[];
  int counter = 0;

  void visit(String node) {
    index[node] = low[node] = counter++;
    stack.add(node);
    onStack.add(node);
    for (final String next in graph[node] ?? const <String>{}) {
      if (!index.containsKey(next)) {
        visit(next);
        low[node] = low[node]! < low[next]! ? low[node]! : low[next]!;
      } else if (onStack.contains(next)) {
        low[node] = low[node]! < index[next]! ? low[node]! : index[next]!;
      }
    }
    if (low[node] == index[node]) {
      final Set<String> group = <String>{};
      String member;
      do {
        member = stack.removeLast();
        onStack.remove(member);
        group.add(member);
      } while (member != node);
      groups.add(group);
    }
  }

  for (final String node in graph.keys.toList()) {
    if (!index.containsKey(node)) visit(node);
  }
  return groups;
}
