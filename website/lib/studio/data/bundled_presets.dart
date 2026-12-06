import 'dart:convert';

import 'package:amped_preset/amped_preset.dart';
import 'package:amped_website/repository.dart';

/// The presets that come with Amped, from the app's own files.
abstract class BundledPresets {
  static const String _folder = 'assets/visualizers';

  /// Each preset as (file, name, source), in the order the app lists them:
  /// the first is the one the studio opens with.
  static List<({String file, String name, String source})> inAppOrder() => [
    for (final file in bundledPresets)
      () {
        final source = repositoryFile('$_folder/$file.ampvis').replaceAll('\r\n', '\n');
        return (file: file, name: Preset.parse(source).name, source: source);
      }(),
  ];

  /// The same, by name, for a menu to list them.
  static List<({String file, String name, String source})> all() =>
      inAppOrder()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// The presets as JSON that can sit inside a script element, for the
  /// studio's script to read.
  static String json() => jsonEncode([
    for (final preset in inAppOrder()) {'file': preset.file, 'name': preset.name, 'source': preset.source},
  ]).replaceAll('<', r'<');
}
