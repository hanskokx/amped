// Prototype only: the labels are not localized.
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// The adapter's controls, beside today's, as each platform would draw them.
/// Picking a platform fakes it for the whole Preferences window.
class PlatformComparison extends StatefulWidget {
  const PlatformComparison({required this.appearance, super.key});

  final AppearanceService appearance;

  @override
  State<PlatformComparison> createState() => _PlatformComparisonState();
}

enum _Fake {
  today("Today"),
  apple("Apple"),
  android("Android"),
  windows("Windows"),
  linux("Linux");

  const _Fake(this.label);

  final String label;

  PlatformLook get look => switch (this) {
    today => PlatformLook.amped,
    apple => PlatformLook.drawnGlass,
    android => PlatformLook.material,
    windows => PlatformLook.fluent,
    linux => PlatformLook.yaru,
  };
}

class _PlatformComparisonState extends State<PlatformComparison> {
  bool _on = true;
  double _level = 0.6;

  @override
  Widget build(BuildContext context) {
    final shown = PlatformLookScope.of(context);
    final platform = _Fake.values.firstWhere((fake) => fake.look == shown);
    final columns = [
      ("Today", PlatformLook.amped),
      if (platform != _Fake.today) (platform.label, platform.look),
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          SegmentedButton<_Fake>(
            segments: [
              for (final platform in _Fake.values)
                ButtonSegment(value: platform, label: Text(platform.label)),
            ],
            selected: {platform},
            onSelectionChanged: (picked) =>
                platformLookOverride.value = picked.single.look,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (title, look) in columns)
                Expanded(
                  key: ValueKey((platform, title)),
                  child: PlatformLookScope(
                    look: look,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        spacing: 16,
                        children: [
                          Text(title),
                          SizedBox(
                            height: 40,
                            child: Center(
                              child: PlatformSegmented(
                                labels: const ["Auto", "Light", "Dark"],
                                selected: widget.appearance.mode.index,
                                onSelected: (index) => widget.appearance
                                    .setMode(ThemeMode.values[index]),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 40,
                            child: Center(
                              child: PlatformSwitch(
                                value: _on,
                                onChanged: (on) => setState(() => _on = on),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 40,
                            child: Center(
                              child: PlatformSlider(
                                value: _level,
                                onChanged: (level) =>
                                    setState(() => _level = level),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 40,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              spacing: 12,
                              children: [
                                for (final icon in PlatformIcon.values)
                                  Icon(icon.of(look), size: 20),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 40,
                            child: Center(
                              child: PlatformButton(
                                label: "Apply",
                                onPressed: () {},
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
