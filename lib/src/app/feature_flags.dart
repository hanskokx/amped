import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart" show kDebugMode;

/// A part of the app that is built but not yet for everyone, switched on
/// through `Arcane.features`.
enum AmpedFeature {
  /// The skin studio, in the Skins menu on the desktop.
  skinStudio,
}

/// What `--dart-define=AMPED_FEATURES=` names, comma separated, such as
/// `skinStudio`.
const String _definedFeatures = String.fromEnvironment("AMPED_FEATURES");

/// Switches on the features that are on in this build: all of them in a debug
/// build, and those named by `--dart-define=AMPED_FEATURES=` otherwise.
/// [defined] stands in for the define in tests.
void configureFeatureFlags({String? defined}) {
  final named = (defined ?? _definedFeatures)
      .split(",")
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toSet();
  for (final feature in AmpedFeature.values) {
    if (kDebugMode || named.contains(feature.name)) {
      Arcane.features.enableFeature(feature);
    } else {
      Arcane.features.disableFeature(feature);
    }
  }
}

/// Whether the skin studio is offered: it is for the desktop, and for builds
/// that have the feature on.
bool get skinStudioAvailable =>
    (Platform.isMacOS || Platform.isWindows || Platform.isLinux) &&
    Arcane.features.isEnabled(AmpedFeature.skinStudio);
