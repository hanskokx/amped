import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "command_state.dart";
import "edit_target.dart";
import "studio_command_id.dart";

/// Runs a command for its key, wherever in [child] the focus is, and enters the
/// menu bar with F10, or with Alt pressed and let go alone. Whatever is deeper,
/// such as the code editor, takes its keys first.
class StudioKeys extends StatefulWidget {
  const StudioKeys({
    required this.states,
    required this.menu,
    required this.isFront,
    required this.child,
    this.enabled = true,
    super.key,
  });

  /// The commands as they are when a key is pressed.
  final CommandStates Function() states;
  final MenuStripController menu;

  /// Whether the window the studio is in is the active one: Alt and F10 are
  /// heard from every window of the app.
  final bool Function() isFront;

  /// Off, no key does anything here.
  final bool enabled;
  final Widget child;

  @override
  State<StudioKeys> createState() => _StudioKeysState();
}

class _StudioKeysState extends State<StudioKeys> with WidgetsBindingObserver {
  // Whether Alt is down and nothing else has happened.
  bool _altAlone = false;

  // The mouse buttons and fingers that are down.
  final Set<int> _held = {};

  // What a key held down does again and again.
  static const _repeating = {
    StudioCommandId.undo,
    StudioCommandId.redo,
    StudioCommandId.zoomIn,
    StudioCommandId.zoomOut,
  };

  static bool _isAlt(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.altLeft || key == LogicalKeyboardKey.altRight;

  // Seen before anything handles it, so that a key taken deeper still counts.
  bool _watch(KeyEvent event) {
    if (!widget.enabled ||
        (defaultTargetPlatform != TargetPlatform.windows &&
            defaultTargetPlatform != TargetPlatform.linux)) {
      return false;
    }
    final keys = HardwareKeyboard.instance;
    if (event is KeyDownEvent) {
      _altAlone =
          _isAlt(event.logicalKey) &&
          keys.logicalKeysPressed.length == 1 &&
          _held.isEmpty;
      if (event.logicalKey == LogicalKeyboardKey.f10 &&
          keys.logicalKeysPressed.length == 1) {
        _enter();
      }
    } else if (event is KeyUpEvent && _isAlt(event.logicalKey) && _altAlone) {
      _altAlone = false;
      _enter();
    }
    return false;
  }

  void _enter() {
    if (!widget.isFront()) return;
    if (ModalRoute.of(context)?.isCurrent ?? true) widget.menu.enter();
  }

  void _pointer(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerSignalEvent) {
      _altAlone = false;
    }
    if (event is PointerDownEvent) {
      _held.add(event.pointer);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _held.remove(event.pointer);
    }
  }

  // Away to another window, as with Alt+Tab.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _altAlone = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_watch);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_watch);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!widget.enabled || event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // AltGr, which Windows reports as Ctrl and right Alt, types a character.
    if (defaultTargetPlatform == TargetPlatform.windows &&
        keyboard.isControlPressed &&
        keyboard.logicalKeysPressed.contains(LogicalKeyboardKey.altRight)) {
      return KeyEventResult.ignored;
    }
    final typing = isTextField(FocusManager.instance.primaryFocus);
    final states = widget.states();
    var kept = false;
    for (final id in StudioCommandId.values) {
      final run = states[id]?.run;
      if (run == null ||
          keyTaken(id, states) ||
          !id.keys.any((k) => k.accepts(event, keyboard))) {
        continue;
      }
      if (typing && id.ofText) return KeyEventResult.ignored;
      if (typing && id.ofPicture) {
        // The Mac's menu bar would take a key left alone.
        kept |=
            defaultTargetPlatform == TargetPlatform.macOS &&
            keyboard.isMetaPressed;
        continue;
      }
      // A held key must not ask for dialog after dialog.
      if (event is! KeyRepeatEvent || _repeating.contains(id)) run();
      return KeyEventResult.handled;
    }
    return kept ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) =>
      FocusScope(autofocus: true, onKeyEvent: _key, child: widget.child);
}
