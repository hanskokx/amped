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
| `StudioPanel`, `Hint` | A boxed panel with a heading, and a line of small print. |
| `StudioButton`, `ToolButton`, `StudioBox` | A button with a label; a toolbar button whose label slides out on hover; the box they are drawn in. |
| `Pressable` | A control that takes a press from the pointer or the keyboard and draws nothing itself. |
| `StudioMenuBox`, `StudioDropdown` | A menu of entries, and a button that opens one. |
| `AmpedTextField`, `StudioCheckbox`, `StudioSlider` | A one-line field, a tick box and a slider. |
| `StudioTabs` | Tabs that pick which of several things is shown. |
| `StudioDialogBox` | A question in a box over the page. |
| `showStudioMenu` | A menu at a point, such as where the pointer was. |
| `StudioIcon`, `StudioIconView` | The studios' outline icons. |

The package holds no user-facing text: every label, tooltip and semantics
string is a parameter, and the studio that mounts the widget passes it from its
own catalog.
