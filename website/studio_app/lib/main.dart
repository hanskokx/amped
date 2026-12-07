import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter/widgets.dart";
import "package:web/web.dart" as web;

import "web_backend.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final host =
      web.document.getElementById("studio-host") as web.HTMLElement? ??
      web.document.body!;
  final backend = await WebBackend.create(host);
  runApp(StudioApp(controller: StudioController(backend: backend)));
}
