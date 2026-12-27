import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// Words long enough not to fit beside anything on a small phone.
const String long = "Download everything from the whole library again now";

const List<DropdownMenuItem<int>> items = [
  DropdownMenuItem(value: 0, child: Text(long)),
  DropdownMenuItem(value: 1, child: Text("one")),
];

void _none() {}
void _ignore(Object? value) {}

/// Every widget of the package with more to say than there is room for.
final Map<String, Widget Function()> widgets = {
  "filled button": () => const PlatformFilledButton(
    onPressed: _none,
    child: Text(long),
  ),
  "filled button with an icon": () => const PlatformFilledButton.icon(
    onPressed: _none,
    icon: PlatformGlyph(Icons.add),
    label: Text(long),
  ),
  "outlined button": () => const PlatformOutlinedButton(
    onPressed: _none,
    child: Text(long),
  ),
  "text button with an icon": () => const PlatformTextButton.icon(
    onPressed: _none,
    icon: PlatformGlyph(Icons.add),
    label: Text(long),
  ),
  "icon buttons": () => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      PlatformIconButton(onPressed: _none, icon: PlatformGlyph(Icons.add)),
      PlatformIconButton.filledTonal(
        onPressed: _none,
        icon: PlatformGlyph(Icons.add),
      ),
    ],
  ),
  "plain button": () => const PlatformButton(label: long, onPressed: _none),
  "floating button": () => const PlatformFloatingButton(
    icon: Icons.add,
    label: long,
    onPressed: _none,
  ),
  "search bar": () => PlatformSearchBar(
    controller: TextEditingController(text: long),
    hintText: long,
    clearTooltip: "clear",
    onChanged: _ignore,
    onSubmitted: _ignore,
  ),
  "text field": () => const PlatformTextField(
    decoration: InputDecoration(
      labelText: long,
      hintText: long,
      helperText: long,
      prefixIcon: PlatformGlyph(Icons.search),
    ),
  ),
  "form box": () => const PlatformFormBox(
    rows: [PlatformFormRow(long, PlatformTextField())],
  ),
  "card and panel": () => const Column(
    children: [
      PlatformCard(child: Text(long)),
      PlatformPanel(child: Text(long)),
    ],
  ),
  "progress": () => const Column(
    children: [
      PlatformProgressRing(),
      PlatformProgressBar(value: 0.5),
    ],
  ),
  "slider": () => const PlatformSlider(
    value: 0.5,
    label: long,
    onChanged: _ignore,
  ),
  "switch, checkbox and radio": () => const RadioGroup<int>(
    groupValue: 0,
    onChanged: _ignore,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PlatformSwitch(value: true, onChanged: _ignore),
        PlatformCheckbox(value: true, onChanged: _ignore),
        PlatformRadio<int>(value: 0),
      ],
    ),
  ),
  "rows with controls": () => const RadioGroup<int>(
    groupValue: 0,
    onChanged: _ignore,
    child: Column(
      children: [
        PlatformCheckboxListTile(
          value: true,
          onChanged: _ignore,
          title: Text(long),
          subtitle: Text(long),
        ),
        PlatformSwitchListTile(
          value: true,
          onChanged: _ignore,
          title: Text(long),
        ),
        PlatformRadioListTile<int>(value: 0, title: Text(long)),
      ],
    ),
  ),
  "list tile and divider": () => const Column(
    children: [
      PlatformListTile(
        leading: PlatformGlyph(Icons.folder),
        title: Text(long),
        subtitle: Text(long),
        trailing: PlatformGlyph(Icons.chevron_right),
      ),
      PlatformDivider(),
    ],
  ),
  "expansion tile": () => const PlatformExpansionTile(
    leading: PlatformGlyph(Icons.folder),
    title: Text(long),
    subtitle: Text(long),
    initiallyExpanded: true,
    children: [Text(long)],
  ),
  "tab bar": () => const DefaultTabController(
    length: 3,
    child: PlatformTabBar(
      tabs: [
        Tab(text: "Installed"),
        Tab(text: "Color themes"),
        Tab(text: "Online browser"),
      ],
    ),
  ),
  "segments": () => const PlatformSegmented(
    labels: ["Automatic", "Always light", "Always dark"],
    selected: 0,
    onSelected: _ignore,
  ),
  "menu button": () => PlatformMenuButton<String>(
    values: const [long],
    label: (value) => value,
    selected: long,
    onSelected: _ignore,
    icon: Icons.sort,
    tooltip: "sort",
  ),
  "drop-down": () => const PlatformDropdownButton<int>(
    value: 0,
    items: items,
    isExpanded: true,
    onChanged: _ignore,
  ),
  "drop-down field": () => const PlatformDropdownFormField<int>(
    initialValue: 0,
    items: items,
    isExpanded: true,
    decoration: InputDecoration(labelText: long),
    onChanged: _ignore,
  ),
  "dialog": () => const PlatformDialog(
    title: Text(long),
    content: Text(long),
    actions: [
      PlatformDialogButton(onPressed: _none, child: Text("Remember me")),
      PlatformDialogButton(onPressed: _none, child: Text("Cancel")),
      PlatformDialogButton(
        primary: true,
        onPressed: _none,
        child: Text("Delete everything"),
      ),
    ],
  ),
  "app bar": () => SizedBox(
    height: 100,
    child: PlatformScaffold(
      appBar: PlatformAppBar(title: const Text(long)),
    ),
  ),
  "chip": () => const PlatformChip(label: Text(long)),
  "filter chip": () => const PlatformFilterChip(
    label: Text(long),
    selected: true,
    onSelected: _ignore,
  ),
  "selectable text": () => const PlatformSelectableText(long),
  "input decorator": () => const PlatformInputDecorator(
    decoration: InputDecoration(labelText: long),
    child: Text(long),
  ),
  "checkbox menu button": () => const PlatformCheckboxMenuButton(
    value: true,
    onChanged: _ignore,
    child: Text(long),
  ),
  "radio menu button": () => const PlatformRadioMenuButton<int>(
    value: 0,
    groupValue: 0,
    onChanged: _ignore,
    child: Text(long),
  ),
  "sidebar": () => const SizedBox(
    height: 400,
    child: PlatformSidebar(
      entries: [
        PlatformSidebarEntry(
          label: long,
          icon: Icons.settings,
          depth: 2,
          selected: true,
          onTap: _none,
        ),
      ],
    ),
  ),
};

void main() {
  for (final look in PlatformLook.values) {
    for (final scale in [1.0, 2.0]) {
      group("${look.name} at text scale $scale", () {
        for (final MapEntry(key: name, value: build) in widgets.entries) {
          // An overflow is an error that fails the test.
          testWidgets("$name fits a small phone", (tester) async {
            tester.view
              ..physicalSize = const Size(320, 568)
              ..devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                builder: (context, app) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: PlatformLookScope(look: look, child: app!),
                ),
                home: Scaffold(body: SingleChildScrollView(child: build())),
              ),
            );
            for (var frame = 0; frame < 8; frame++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          });
        }
      });
    }
  }
}
