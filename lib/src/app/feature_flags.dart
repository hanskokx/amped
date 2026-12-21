import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart" show kDebugMode;

/// A part of the app that is built but not yet for everyone, switched on
/// through `Arcane.features`.
enum AmpedFeature {
  /// The skin studio, in the Skins menu on the desktop.
  skinStudio(desktopOnly: true);

  const AmpedFeature({this.desktopOnly = false});

  /// Whether the feature is for the desktop apps alone.
  final bool desktopOnly;

  /// What `--dart-define=AMPED_FEATURES=` names, comma separated, such as
  /// `skinStudio`.
  static const String _defined = String.fromEnvironment("AMPED_FEATURES");

  /// Whether the feature is offered here: it is on in this build, and this is
  /// a platform it is for.
  bool get isAvailable =>
      Arcane.features.isEnabled(this) &&
      (!desktopOnly ||
          Platform.isMacOS ||
          Platform.isWindows ||
          Platform.isLinux);

  /// Switches on the features that are on in this build: all of them in a
  /// debug build, and those named by `--dart-define=AMPED_FEATURES=`
  /// otherwise. [defined] stands in for the define in tests.
  static void configure({String? defined}) {
    final named = (defined ?? _defined)
        .split(",")
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet();
    for (final feature in values) {
      if (kDebugMode || named.contains(feature.name)) {
        Arcane.features.enableFeature(feature);
      } else {
        Arcane.features.disableFeature(feature);
      }
    }
  }
}
