import "dart:async";

import "package:flutter/foundation.dart";

import "studio_command_id.dart";

/// What a command can do now.
@immutable
class CommandState {
  const CommandState(this.run, {this.checked, this.label});

  /// What picking it does; null dims it.
  final VoidCallback? run;

  /// Whether it is ticked; null for one with nothing to tick.
  final bool? checked;

  /// In place of the command's own name, such as Stop for Run.
  final String? label;
}

/// The states of the commands that whoever gives them can speak for.
typedef CommandStates = Map<StudioCommandId, CommandState>;

/// Whether the key of [id] is another command's while [states] stand: Go to
/// symbol gives Mod+T to Free transform wherever there is one, dimmed or not.
bool keyTaken(StudioCommandId id, CommandStates states) =>
    id == StudioCommandId.goToSymbol &&
    states.containsKey(StudioCommandId.transform);

/// What the drawing editor of the active pane can do. It publishes its states
/// here and the menus, the keys and the palette read them.
class EditorCommands extends ChangeNotifier {
  CommandStates _states = const {};
  Object? _owner;
  bool _disposed = false;

  CommandStates get states => _states;

  /// Takes [states] from [owner], telling listeners where what can be run, what
  /// is ticked or what is named has changed.
  void publish(Object owner, CommandStates states) {
    final same =
        _states.length == states.length &&
        states.entries.every((entry) {
          final was = _states[entry.key];
          return was != null &&
              (was.run == null) == (entry.value.run == null) &&
              was.checked == entry.value.checked &&
              was.label == entry.value.label;
        });
    _owner = owner;
    // The newest callbacks are kept either way.
    _states = states;
    if (!same) notifyListeners();
  }

  /// Has listeners ask again about what depends on the editor, such as the
  /// layers picked in it.
  void refresh() {
    if (!_disposed) notifyListeners();
  }

  /// Drops the states of [owner], if they are the ones held.
  void withdraw(Object owner) {
    if (owner != _owner) return;
    _owner = null;
    if (_states.isEmpty) return;
    _states = const {};
    // An editor withdraws while widgets are being built.
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
