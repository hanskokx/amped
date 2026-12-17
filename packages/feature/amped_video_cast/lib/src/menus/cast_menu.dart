import "dart:async";
import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:window_dock/window_dock.dart";

import "../generated/video_cast_localizations.dart";
import "../services/video_cast.dart";

/// The Cast item of the video menu: the devices to play on, and the way
/// back while casting.
abstract final class CastMenu {
  /// [canStart] says whether what is playing can be sent to a device; a
  /// cast that is on always can be stopped.
  static NativeMenuItem item({
    required AppLocalizations localizations,
    required VideoCastController device,
    required bool canStart,
    required Future<void> Function(CastTarget target) onCast,
  }) {
    final l = lookupVideoCastLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    final casting = device.active || device.connecting;
    if (!casting && device.targets.isEmpty && !device.discovering) {
      device.discover();
    }
    return NativeMenuItem(
      label: l.videoCast,
      enabled: casting || canStart,
      children: [
        if (casting) ...[
          NativeMenuItem(
            label: l.videoCastingTo(device.current?.name ?? ""),
            enabled: false,
          ),
          NativeMenuItem(label: l.videoCastStop, onSelected: device.stop),
        ] else ...[
          for (final target in device.targets)
            NativeMenuItem(
              label: target.name,
              onSelected: () => unawaited(onCast(target)),
            ),
          if (device.targets.isEmpty)
            NativeMenuItem(
              label: device.discovering
                  ? l.videoCastSearching
                  : l.videoCastNone,
              enabled: false,
            ),
          if (!device.discovering) ...[
            const NativeMenuItem.separator(),
            NativeMenuItem(
              label: l.videoCastSearchAgain,
              onSelected: device.discover,
            ),
          ],
        ],
      ],
    );
  }
}
