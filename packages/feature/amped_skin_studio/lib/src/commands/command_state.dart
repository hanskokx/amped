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
