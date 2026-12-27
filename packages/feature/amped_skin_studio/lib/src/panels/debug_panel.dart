import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:material_ui/material_ui.dart";

import "../debug/skin_debug_session.dart";
import "../generated/skin_studio_localizations.dart";

/// The debugger: its commands, where a script is stopped, the call stack, the
/// variables, the watches and the breakpoints.
class DebugPanel extends StatelessWidget {
  const DebugPanel({required this.session, required this.onGoTo, super.key});

  final SkinDebugSession session;

  /// Shows a place in the source.
  final void Function(String file, int line, int column) onGoTo;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final pause = session.stop;
        final paused = session.isPaused;
        final at = pause?.position;
        return ListView(
          padding: const EdgeInsets.all(8),
          children: [
            Text(l10n.skinStudioDebugger, style: theme.textTheme.titleSmall),
            Wrap(
              children: [
                for (final (label, icon, run) in [
                  (l10n.skinStudioResume, Icons.play_arrow, session.resume),
                  (l10n.skinStudioStepOver, Icons.redo, session.stepOver),
                  (l10n.skinStudioStepInto, Icons.south_east, session.stepInto),
                  (l10n.skinStudioStepOut, Icons.north_east, session.stepOut),
                ])
                  PlatformIconButton(
                    tooltip: label,
                    icon: PlatformGlyph(icon, size: 18),
                    onPressed: paused ? run : null,
                  ),
                PlatformIconButton(
                  tooltip: l10n.skinStudioPause,
                  icon: const PlatformGlyph(Icons.pause, size: 18),
                  onPressed: session.attached && !paused ? session.pause : null,
                ),
              ],
            ),
            Text(
              pause == null
                  ? session.attached
                        ? l10n.skinStudioDebugRunning
                        : l10n.skinStudioDebugIdle
                  : at == null
                  ? l10n.skinStudioPausedIn(pause.script)
                  : l10n.skinStudioPausedAt(at.file, at.line),
            ),
            if (paused) ...[
              _Heading(l10n.skinStudioCallStack),
              for (final (i, frame) in session.callStack.indexed)
                PlatformListTile(
                  dense: true,
                  selected: i == session.frame,
                  title: Text("${frame.function ?? pause?.script}"),
                  subtitle: frame.position == null
                      ? null
                      : Text("${frame.position}"),
                  onTap: () {
                    session.frame = i;
                    final p = frame.position;
                    if (p != null) onGoTo(p.file, p.line, p.column);
                  },
                ),
              _Variables(l10n.skinStudioLocals, session.locals),
              _Variables(l10n.skinStudioGlobals, session.globals),
            ],
            _Heading(l10n.skinStudioWatches),
            for (final MapEntry(:key, :value) in session.watchValues.entries)
              _Row(
                text: "$key = ${value ?? l10n.skinStudioNoValue}",
                removeLabel: l10n.skinStudioRemove,
                onRemove: () => session.removeWatch(key),
              ),
            PlatformTextField(
              decoration: InputDecoration(
                isDense: true,
                hintText: l10n.skinStudioAddWatch,
              ),
              onSubmitted: session.addWatch,
            ),
            _Heading(l10n.skinStudioBreakpoints),
            for (final b in session.breakpoints)
              _Row(
                text: "${b.file}:${b.line}",
                removeLabel: l10n.skinStudioRemove,
                onTap: () => onGoTo(b.file, b.line, 1),
                onRemove: () => session.toggleBreakpoint(b.file, b.line),
              ),
          ],
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _Variables extends StatelessWidget {
  const _Variables(this.title, this.variables);

  final String title;
  final List<MakiVariableView> variables;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Heading(title),
      for (final v in variables) Text("${v.name} = ${v.value}"),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.text,
    required this.removeLabel,
    required this.onRemove,
    this.onTap,
  });

  final String text;
  final String removeLabel;
  final VoidCallback onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PlatformInkWell(onTap: onTap, child: Text(text)),
      ),
      PlatformIconButton(
        tooltip: removeLabel,
        icon: const PlatformGlyph(Icons.close, size: 14),
        onPressed: onRemove,
      ),
    ],
  );
}
