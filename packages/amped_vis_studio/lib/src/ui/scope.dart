import "package:flutter/widgets.dart";

import "../model/controller.dart";

/// Gives the studio's widgets its controller.
class StudioScope extends InheritedNotifier<StudioController> {
  const StudioScope({
    required StudioController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static StudioController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StudioScope>()!.notifier!;

  /// The controller, without asking to be told when it changes.
  static StudioController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StudioScope>()!.notifier!;
}
