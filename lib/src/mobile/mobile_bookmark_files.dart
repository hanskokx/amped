import "dart:io";

import "package:file_selector/file_selector.dart";
import "package:path_provider/path_provider.dart";

import "device_bridge.dart";

/// Lets any file be picked: Android hands a `.json` file over under whatever
/// type the app that keeps it says.
const _anyFile = XTypeGroup(
  label: "bookmarks",
  mimeTypes: ["*/*"],
  uniformTypeIdentifiers: ["public.item"],
);

/// Lets the user pick a file of bookmarks and gives the path of the copy the
/// system makes of it, null when cancelled.
Future<String?> pickBookmarkFile() async =>
    (await openFile(acceptedTypeGroups: const [_anyFile]))?.path;

/// Offers a file called [name] with [text] to other apps, to save or send. The
/// file stays, as they may read it after this is done.
Future<void> shareTextFile(
  DeviceBridge bridge,
  String name,
  String text,
) async {
  // The folder that Android lends other apps files from.
  final folder = await Directory(
    "${(await getTemporaryDirectory()).path}/amped_share",
  ).create(recursive: true);
  final file = await File("${folder.path}/$name").writeAsString(text);
  await bridge.shareFile(file.path);
}
