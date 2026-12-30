import "dart:async";
import "dart:io";
import "dart:ui" show PlatformDispatcher;

import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart" show basicLocaleListResolution;
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

/// Makes the offline downloads, gives them to [sources] (which plays a copy
/// before it streams, and downloads new episodes into them) and loads the
/// saved queue.
///
/// The copies live in a `downloads` folder in the application support
/// directory on every platform: it is private to the app, the system doesn't
/// clear it as it may a cache, and on desktop it is the usual per-user data
/// folder. Downloads run while the app runs; a queue cut short by quitting
/// continues at the next start. Why one failed is kept in the user's language.
/// A phone passes [isMetered], to hold downloads off a connection it pays for.
DownloadManager setUpDownloads(
  LibrarySourceManager sources,
  KeyValueStore store, {
  Future<bool> Function()? isMetered,
}) {
  if (Injector.instance.isRegistered<DownloadManager>()) {
    Injector.instance.unregister<DownloadManager>();
  }
  final settings = DownloadSettings(store);
  final downloads = DownloadManager(
    store: store,
    settings: settings,
    isMetered: isMetered,
    directory: () async => Directory(
      p.join((await getApplicationSupportDirectory()).path, "downloads"),
    ),
    urlOf: sources.resolve,
    describeError: (error) => sourceFailureOf(error).describe(
      lookupAppLocalizations(
        basicLocaleListResolution(
          PlatformDispatcher.instance.locales,
          AppLocalizations.supportedLocales,
        ),
      ),
    ),
  );
  Injector.instance.registerSingleton<DownloadManager>(downloads);
  sources
    ..downloads = downloads
    ..downloadSettings = settings;
  unawaited(
    downloads.restore().catchError((Object error) {
      Arcane.log(
        "Could not restore the downloads",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "DownloadManager",
      );
    }),
  );
  return downloads;
}
