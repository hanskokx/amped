import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/skin_studio_host.dart";
import "../controller/recent_skins.dart";
import "../generated/skin_studio_localizations.dart";

/// What the studio shows while no skin is open: the ways to start one, beside
/// the skins it had lately.
class SkinStudioStartPage extends StatefulWidget {
  const SkinStudioStartPage({required this.host, super.key});

  final SkinStudioHost host;

  @override
  State<SkinStudioStartPage> createState() => _SkinStudioStartPageState();
}

class _SkinStudioStartPageState extends State<SkinStudioStartPage> {
  late final RecentSkins _recents = RecentSkins(widget.host.store);
  // The paths that are no longer there.
  Set<String> _gone = const {};
  // The name of the skin that last could not be opened.
  String? _failed;

  @override
  void initState() {
    super.initState();
    _look();
  }

  Future<void> _look() async {
    final gone = {
      for (final skin in _recents.all)
        if (!await widget.host.isThere(skin.path)) skin.path,
    };
    if (mounted) setState(() => _gone = gone);
  }

  Future<void> _attempt(Future<String?> Function() open) async {
    setState(() => _failed = null);
    final failed = await open();
    if (failed == null || !mounted) return;
    setState(() => _failed = failed);
    await _look();
  }

  Future<void> _forget(RecentSkin skin) async {
    await _recents.remove(skin.path);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => StudioTheme(
    child: Builder(
      builder: (context) => Localizations.override(
        context: context,
        delegates: const [SkinStudioLocalizations.delegate],
        child: Builder(
          builder: (context) {
            final l10n = SkinStudioLocalizations.of(context);
            final start = _Start(
              host: widget.host,
              onOpen: () => _attempt(widget.host.open),
              onOpenFolder: () => _attempt(widget.host.openFolder),
            );
            final recent = _Recent(
              skins: _recents.all,
              gone: _gone,
              failed: _failed,
              onOpen: (skin) => _attempt(() => widget.host.openPath(skin.path)),
              onForget: _forget,
            );
            return SizedBox.expand(
              child: Material(
                color: AmpedColors.background,
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 24,
                          children: [
                            Text(
                              l10n.skinStudioWelcomeTitle,
                              style: AmpedText.rem(2, weight: FontWeight.w700),
                            ),
                            if (box.maxWidth >= 720)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 48,
                                children: [
                                  Expanded(child: start),
                                  Expanded(child: recent),
                                ],
                              )
                            else ...[
                              start,
                              recent,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Start extends StatelessWidget {
  const _Start({
    required this.host,
    required this.onOpen,
    required this.onOpenFolder,
  });

  final SkinStudioHost host;
  final VoidCallback onOpen;
  final VoidCallback onOpenFolder;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _Heading(l10n.skinStudioWelcomeStart),
        _NewSkin(
          title: l10n.skinStudioWelcomeNewClassic,
          badge: l10n.skinStudioWelcomeRecommended,
          body: l10n.skinStudioWelcomeClassicBody,
          recommended: true,
          onPressed: () => host.create(SkinKind.classic),
        ),
        _NewSkin(
          title: l10n.skinStudioWelcomeNewModern,
          badge: l10n.skinStudioWelcomeAdvanced,
          body: l10n.skinStudioWelcomeModernBody,
          recommended: false,
          onPressed: () => host.create(SkinKind.modern),
        ),
        Text(
          l10n.skinStudioWelcomeConversionNote,
          style: AmpedText.rem(0.85, color: AmpedColors.muted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StudioButton(
              label: l10n.skinStudioWelcomeOpenFile,
              onPressed: onOpen,
            ),
            StudioButton(
              label: l10n.skinStudioWelcomeOpenFolder,
              onPressed: onOpenFolder,
            ),
          ],
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: AmpedText.rem(1.15, weight: FontWeight.w600)),
  );
}

/// A kind of skin to start, with what it is. The recommended one is outlined
/// in the accent.
class _NewSkin extends StatelessWidget {
  const _NewSkin({
    required this.title,
    required this.badge,
    required this.body,
    required this.recommended,
    required this.onPressed,
  });

  final String title;
  final String badge;
  final String body;
  final bool recommended;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: AmpedColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(
        color: recommended ? AmpedColors.accent : AmpedColors.line,
        width: recommended ? 1.5 : 1,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: AmpedText.rem(1, weight: FontWeight.w600)),
                Text(
                  badge,
                  style: AmpedText.rem(
                    0.75,
                    color: recommended
                        ? AmpedColors.accentSoft
                        : AmpedColors.hot,
                  ),
                ),
              ],
            ),
            Text(body, style: AmpedText.rem(0.85, color: AmpedColors.muted)),
          ],
        ),
      ),
    ),
  );
}

class _Recent extends StatelessWidget {
  const _Recent({
    required this.skins,
    required this.gone,
    required this.failed,
    required this.onOpen,
    required this.onForget,
  });

  final List<RecentSkin> skins;
  final Set<String> gone;
  final String? failed;
  final ValueChanged<RecentSkin> onOpen;
  final ValueChanged<RecentSkin> onForget;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _Heading(l10n.skinStudioWelcomeRecent),
        if (failed case final name?)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.skinStudioWelcomeOpenFailed(name),
              style: AmpedText.rem(0.85, color: AmpedColors.bad),
            ),
          ),
        if (skins.isEmpty)
          Text(
            l10n.skinStudioWelcomeNoRecent,
            style: AmpedText.rem(0.85, color: AmpedColors.muted),
          ),
        for (final skin in skins)
          ListTile(
            key: ValueKey(skin.path),
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(skin.name, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              [
                skin.kind == SkinKind.classic
                    ? l10n.skinStudioKindClassic
                    : l10n.skinStudioKindModern,
                if (gone.contains(skin.path))
                  l10n.skinStudioWelcomeMissing
                else
                  skin.folder,
              ].join(" · "),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            textColor: gone.contains(skin.path) ? AmpedColors.muted : null,
            onTap: () => onOpen(skin),
            trailing: IconButton(
              tooltip: l10n.skinStudioWelcomeForget(skin.name),
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => onForget(skin),
            ),
          ),
      ],
    );
  }
}
