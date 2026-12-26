import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/skin_studio_host.dart";
import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";
import "../graphics/window_view.dart";

/// The skin as it looks, beside the files it is made of: a classic skin's
/// windows drawn from its bitmaps, a modern skin's loaded by the renderer and
/// loaded again a moment after a file changes.
class PreviewPanel extends StatefulWidget {
  const PreviewPanel({required this.controller, required this.host, super.key});

  final SkinStudioController controller;
  final SkinStudioHost host;

  /// How long after the last change a modern skin is loaded again.
  static const Duration delay = Duration(milliseconds: 600);

  @override
  State<PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends State<PreviewPanel> {
  SkinRender? _render;
  bool _loading = false;
  StreamSubscription<SkinFileChange>? _changes;
  Timer? _timer;
  // Only the newest of the loads asked for is kept.
  int _asked = 0;

  bool get _modern => widget.controller.project.kind == SkinKind.modern;

  @override
  void initState() {
    super.initState();
    if (!_modern) return;
    _changes = widget.controller.project.files.changes.listen((_) {
      _timer?.cancel();
      _timer = Timer(PreviewPanel.delay, _load);
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    final asked = ++_asked;
    setState(() => _loading = true);
    final render = await widget.host.render(widget.controller.project);
    if (!mounted || asked != _asked) return render?.dispose();
    final old = _render;
    setState(() {
      _render = render;
      _loading = false;
    });
    // Its picture is on screen until the next frame.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_changes?.cancel());
    _render?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final render = _render;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelHeader(
          title: l10n.skinStudioPreview,
          actions: [
            if (_modern)
              PlatformTextButton(
                onPressed: _loading ? null : _load,
                child: Text(l10n.skinStudioRefresh),
              ),
          ],
        ),
        Expanded(
          child: _modern
              ? render == null
                    ? Center(
                        child: _loading
                            ? const PlatformProgressRing()
                            : Text(l10n.skinStudioPreviewUnavailable),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(8),
                        child: WasabiSkinPreview(
                          controller: render.controller,
                          placeholder: Center(
                            child: ListenableBuilder(
                              listenable: render.controller,
                              builder: (context, _) => render.controller.failed
                                  ? Text(l10n.skinStudioPreviewUnavailable)
                                  : const PlatformProgressRing(),
                            ),
                          ),
                        ),
                      )
              : ClassicWindowView(
                  listColors: widget.controller.listColors,
                  windows: ClassicWindow.values,
                  sheet: (name) {
                    final at = widget.controller.sheetPath(name);
                    return at == null ? null : widget.controller.bitmapFor(at);
                  },
                  picked: null,
                  onPick: (sprite) {
                    final at = widget.controller.sheetPath(sprite.sheet);
                    if (at == null) return;
                    widget.controller
                      ..open(at)
                      ..pickRegion(at, sprite.id);
                  },
                ),
        ),
      ],
    );
  }
}
