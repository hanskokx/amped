import "dart:async";

import "package:flutter/widgets.dart";

/// Whether full-screen controls show: they appear as the mouse moves and go
/// once it has rested, unless it rests on them.
class IdleControls extends ValueNotifier<bool> {
  IdleControls({required this.idleTime, this._held}) : super(true);

  /// How long the controls stay after the mouse last moved.
  final Duration idleTime;

  /// Whether something else keeps them shown, such as an open list.
  final bool Function()? _held;

  /// Whether the mouse is on the controls.
  bool over = false;

  Timer? _hide;

  /// Shows the controls and starts the wait to hide them.
  void wake() {
    _hide?.cancel();
    _hide = Timer(idleTime, () {
      if (!over && !(_held?.call() ?? false)) value = false;
    });
    value = true;
  }

  /// Shows the controls until the mouse next moves them on.
  void show() {
    _hide?.cancel();
    value = true;
  }

  /// Hides the controls at once.
  void hide() {
    _hide?.cancel();
    value = false;
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }
}

/// A full-screen control that fades with [controls], and keeps them shown
/// while the mouse is on it.
class IdleFade extends StatelessWidget {
  const IdleFade({required this.controls, required this.child, super.key});

  final IdleControls controls;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controls,
      builder: (context, shown, _) => IgnorePointer(
        ignoring: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: MouseRegion(
            onEnter: (_) => controls.over = true,
            onExit: (_) {
              controls.over = false;
              // Hiding them also takes the mouse off them.
              if (controls.value) controls.wake();
            },
            child: child,
          ),
        ),
      ),
    );
  }
}
