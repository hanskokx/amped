import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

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
