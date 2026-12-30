import "dart:async";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/widgets.dart";

import "command_state.dart";
import "studio_command_id.dart";

/// Whether [node] is that of a text field.
bool isTextField(FocusNode? node) {
  final context = node?.context;
  return context != null &&
      context.mounted &&
      (context.widget is EditableText ||
          context.findAncestorWidgetOfExactType<EditableText>() != null);
}

/// The text field with the focus, or the one that had it before a menu took
/// it, and Edit's commands for that field.
class EditTarget extends ChangeNotifier {
  EditTarget({required this.menuOpen}) {
    FocusManager.instance.addListener(_follow);
    // While widgets are being built, the one with the focus may be on its way
    // out and cannot be asked about until the frame is done.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) _follow();
      });
    } else {
      _node = FocusManager.instance.primaryFocus;
      _typing = isTextField(_node);
    }
  }

  /// Whether a menu has the focus, which leaves the field the target.
  final bool Function() menuOpen;

  FocusNode? _node;
  bool _typing = false;

  /// Whether the target is a text field.
  bool get typing => _typing;

  void _follow() {
    if (menuOpen()) return;
    _node = FocusManager.instance.primaryFocus;
    final typing = isTextField(_node);
    if (typing == _typing) return;
    _typing = typing;
    // The focus may move while widgets are being built.
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    FocusManager.instance.removeListener(_follow);
    super.dispose();
  }

  void _invoke(Intent intent) {
    final context = _node?.context;
    if (context != null) Actions.maybeInvoke(context, intent);
  }

  // The code editor copies and cuts in ways of its own: a whole line with
  // nothing selected, and every selection with several carets.
  CodeEditorState? get _code =>
      _node?.context?.findAncestorStateOfType<CodeEditorState>();

  /// Edit's commands for the field, or none while nothing is typed into.
  CommandStates get states {
    if (!_typing) return const {};
    const cause = SelectionChangedCause.toolbar;
    return {
      StudioCommandId.undo: CommandState(
        () => _invoke(const UndoTextIntent(cause)),
      ),
      StudioCommandId.redo: CommandState(
        () => _invoke(const RedoTextIntent(cause)),
      ),
      StudioCommandId.cut: CommandState(() {
        if (_code?.copySpecial(cut: true) ?? false) return;
        _invoke(const CopySelectionTextIntent.cut(cause));
      }),
      StudioCommandId.copy: CommandState(() {
        if (_code?.copySpecial(cut: false) ?? false) return;
        _invoke(CopySelectionTextIntent.copy);
      }),
      StudioCommandId.paste: CommandState(
        () => _invoke(const PasteTextIntent(cause)),
      ),
      StudioCommandId.delete: CommandState(
        () => _invoke(const DeleteCharacterIntent(forward: true)),
      ),
      StudioCommandId.selectAll: CommandState(() {
        _code?.singleCaret();
        _invoke(const SelectAllTextIntent(cause));
      }),
    };
  }
}
