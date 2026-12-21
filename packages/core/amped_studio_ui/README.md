# amped_studio_ui

The widgets the visualizer studio and the skin studio share. A studio is a
feature, and a feature never depends on another, so what two studios both need
lives here.

| Widget | What it is |
| --- | --- |
| `SplitBar` | The bar that is dragged, or moved with the arrow keys, to resize two panes. It reports movement and draws nothing but what its `builder` gives it, so each studio keeps its own look. |
| `SplitPane` | Two panes with a `SplitBar` between them, along either axis. |
| `StudioTabStrip` | A strip of tabs, each with a name, a mark for unsaved changes and a close button. |
| `PanelHeader` | The heading line of a panel, with actions across from the title. |

The package holds no user-facing text: every label, tooltip and semantics
string is a parameter, and the studio that mounts the widget passes it from its
own catalog.
