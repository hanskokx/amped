import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "structure.dart";

bool _registered = false;

/// Lists, with the app's licenses, the one of the Roboto fonts carried here.
/// Only the first call does.
void registerPlatformLicenses({AssetBundle? bundle}) {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ["Roboto"],
      await (bundle ?? rootBundle).loadString(
        "packages/amped_platform_ui/fonts/Roboto_LICENSE.txt",
      ),
    );
  });
}

/// The page that lists the licenses.
class PlatformLicensePage extends LicensePage {
  const PlatformLicensePage({
    super.applicationName,
    super.applicationVersion,
    super.key,
  });
}

/// Opens a [PlatformLicensePage].
void showPlatformLicensePage({
  required BuildContext context,
  String? applicationName,
  String? applicationVersion,
}) => unawaited(
  Navigator.of(context).push(
    platformPageRoute<void>(
      context: context,
      builder: (context) => PlatformLicensePage(
        applicationName: applicationName,
        applicationVersion: applicationVersion,
      ),
    ),
  ),
);
