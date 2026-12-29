import "dart:math";

import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "dot_grid_handle.dart";
import "studio_layout.dart";

/// A panel beside a picture, such as its layers.
class EditorPanel {
  const EditorPanel({
    required this.id,
    required this.title,
    required this.icon,
    required this.open,
    required this.onToggle,
    required this.builder,
    this.height = 220,
    this.contentHeight,
    this.edge = DockableToolbarDockEdge.right,
    this.when,
    this.share,
  });

  final String id;
  final String title;
  final IconData icon;
  final bool open;

  /// Opens a closed panel, or closes it.
  final VoidCallback onToggle;

  /// Builds what fills the panel.
  final WidgetBuilder builder;

  /// How tall it is until it is resized.
  final double height;

  /// The height its content needs to be whole; a shorter panel scrolls. Null
  /// where the content fits itself to the panel.
  final double? contentHeight;

  /// The side it starts docked to.
  final DockableToolbarDockEdge edge;

  /// Whether there is anything for it to show now; null where there always is.
  final bool Function()? when;

  /// Its part of the height of a side, beside the other panels', until they
  /// are resized; null where they are shared evenly.
  final double? share;
}

/// A toolbar of the drawing editor, laid out along the edge it is at.
class EditorToolbar {
  const EditorToolbar({
    required this.id,
    required this.title,
    required this.edge,
    required this.builder,
  });

  final String id;

  /// What a screen reader calls it.
  final String title;

  /// Where it starts.
  final DockableToolbarDockEdge edge;
  final Widget Function(BuildContext context, Axis axis) builder;
}

/// The picture with its toolbars and panels about it, each dragged and docked
/// where the person wants it.
class DrawingSurface extends StatelessWidget {
  const DrawingSurface({
    required this.layout,
    required this.toolbars,
    required this.panels,
    required this.child,
    super.key,
  });

  final StudioLayout layout;
  final List<EditorToolbar> toolbars;
  final List<EditorPanel> panels;
  final Widget child;

  /// The least room the toolbars are laid out in. A smaller pane scrolls:
  /// the toolbar layout fails when the canvas would have less than nothing.
  static const Size minSize = Size(360, 420);

  // The scroll views are always there, so that the editor under them keeps
  // its state as the pane is resized.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: max(constraints.maxWidth, minSize.width),
          height: max(constraints.maxHeight, minSize.height),
          child: _Toolbars(this),
        ),
      ),
    ),
  );
}

class _Toolbars extends StatelessWidget {
  const _Toolbars(this.surface);

  final DrawingSurface surface;

  static Axis _axis(DockableToolbarOrientation orientation) =>
      orientation == DockableToolbarOrientation.horizontal
      ? Axis.horizontal
      : Axis.vertical;

  DockableToolbarPlacement _docked(DockableToolbarDockEdge edge) =>
      DockableToolbarPlacement(
        offset: const Offset(16, 16),
        orientation: switch (edge) {
          DockableToolbarDockEdge.left ||
          DockableToolbarDockEdge.right => DockableToolbarOrientation.vertical,
          _ => DockableToolbarOrientation.horizontal,
        },
        dockEdge: edge,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    // Themed by the [StudioTheme] around the studio.
    return DockableToolbarSurface(
      canvasPadding: EdgeInsets.zero,
      tabbedPanels: true,
      resizablePanels: true,
      toolbars: [
        for (final bar in surface.toolbars)
          DockableToolbarEntry(
            id: bar.id,
            expand: true,
            dragHandleBuilder: (context, orientation) =>
                DotGridHandle(toolbar: _axis(orientation)),
            dragHandleLabel: l10n.skinStudioMoveNamed(bar.title),
            orientationToggleTooltip: l10n.skinStudioTurnToolbar,
            initialPlacement: surface.layout.placementOf(
              bar.id,
              _docked(bar.edge),
            ),
            onPlacementChanged: (p) => surface.layout.place(bar.id, p),
            builder: (context, orientation) =>
                bar.builder(context, _axis(orientation)),
          ),
        for (final panel in surface.panels)
          if (panel.open && (panel.when?.call() ?? true))
            DockablePanelEntry(
              id: panel.id,
              title: panel.title,
              dragHandleLabel: l10n.skinStudioMoveNamed(panel.title),
              closeLabel: l10n.skinStudioClose,
              collapseLabel: l10n.skinStudioCollapsePanel,
              expandLabel: l10n.skinStudioExpandPanel,
              initialSize: Size(240, panel.height),
              contentHeight: panel.contentHeight,
              initialPlacement: surface.layout.placementOf(
                panel.id,
                _docked(panel.edge).copyWith(flex: panel.share),
              ),
              onPlacementChanged: (p) => surface.layout.place(panel.id, p),
              onClose: panel.onToggle,
              builder: (context, _) => panel.builder(context),
            ),
      ],
      child: surface.child,
    );
  }
}
