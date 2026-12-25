import "package:flutter/widgets.dart";

import "model/controller.dart";
import "studio_view.dart";
import "theme/colors.dart";
import "theme/text.dart";

/// The studio as an app of its own: what a view needs around it (the
/// shortcuts, the text editing and the focus) and the studio in it.
class StudioApp extends StatelessWidget {
  const StudioApp({required this.controller, super.key});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: context.amped.background,
      debugShowCheckedModeBanner: false,
      textStyle: AmpedText.base.copyWith(color: context.amped.text),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: StudioView(controller: controller),
    );
  }
}
