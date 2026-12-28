import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../commands/command_state.dart";
import "../commands/studio_command_id.dart";
import "../contracts/skin_studio_host.dart";
import "../controller/recent_skins.dart";
import "../generated/skin_studio_localizations.dart";
import "studio_menu_frame.dart";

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
              child: PlatformMaterial(
                color: context.amped.background,
                child: StudioMenuFrame(
                  host: widget.host,
                  onOpenRecent: (path) =>
                      _attempt(() => widget.host.openPath(path)),
                  states: () => {
                    StudioCommandId.newClassic: CommandState(
                      () => widget.host.create(SkinKind.classic),
                    ),
                    StudioCommandId.newModern: CommandState(
                      () => widget.host.create(SkinKind.modern),
                    ),
                    StudioCommandId.open: CommandState(
                      () => _attempt(widget.host.open),
                    ),
                    StudioCommandId.openFolder: CommandState(
                      () => _attempt(widget.host.openFolder),
                    ),
                  },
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
                              _Title(l10n.skinStudioWelcomeTitle),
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
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// The page's name, lettered as the website's headings are: the last word in
/// the accent's sweep into the hot color and back.
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = AmpedText.rem(
      2.6,
      weight: FontWeight.w700,
    ).copyWith(letterSpacing: -1.2);
    final cut = text.lastIndexOf(" ") + 1;
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: Wrap(
        children: [
          if (cut > 0) Text(text.substring(0, cut), style: style),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: LinearGradient(
              colors: [
                context.amped.accentSoft,
                context.amped.hot,
                context.amped.accentSoft,
              ],
              transform: const GradientRotation(0.17),
            ).createShader,
            child: Text(text.substring(cut), style: style),
          ),
        ],
      ),
    );
  }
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
          kind: SkinKind.classic,
          title: l10n.skinStudioWelcomeNewClassic,
          badge: l10n.skinStudioWelcomeRecommended,
          body: l10n.skinStudioWelcomeClassicBody,
          onPressed: () => host.create(SkinKind.classic),
        ),
        _NewSkin(
          kind: SkinKind.modern,
          title: l10n.skinStudioWelcomeNewModern,
          badge: l10n.skinStudioWelcomeAdvanced,
          body: l10n.skinStudioWelcomeModernBody,
          onPressed: () => host.create(SkinKind.modern),
        ),
        Wrap(
          spacing: 8,
          children: [
            _OpenButton(
              icon: Icons.insert_drive_file_outlined,
              label: l10n.skinStudioWelcomeOpenFile,
              onPressed: onOpen,
            ),
            _OpenButton(
              icon: Icons.folder_open_outlined,
              label: l10n.skinStudioWelcomeOpenFolder,
              onPressed: onOpenFolder,
            ),
          ],
        ),
        PlatformDivider(height: 16, color: context.amped.line),
        Text(
          l10n.skinStudioWelcomeConversionNote,
          style: AmpedText.rem(0.85, color: context.amped.muted),
        ),
      ],
    );
  }
}

class _OpenButton extends StatelessWidget {
  const _OpenButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PlatformTextButton.icon(
    onPressed: onPressed,
    icon: PlatformGlyph(icon, size: 18),
    label: Text(label),
    style: TextButton.styleFrom(foregroundColor: context.amped.accentSoft),
  );
}

/// The color and icon a kind of skin is shown with.
extension on SkinKind {
  Color colorIn(BuildContext context) => switch (this) {
    SkinKind.classic => context.amped.accentSoft,
    SkinKind.modern => context.amped.hot,
  };

  IconData get icon => switch (this) {
    SkinKind.classic => Icons.brush_outlined,
    SkinKind.modern => Icons.code,
  };
}

/// The icon of a kind of skin on a tile of its color.
class _KindIcon extends StatelessWidget {
  const _KindIcon(this.kind, {this.size = 40});

  final SkinKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: kind.colorIn(context).withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(size / 4),
    ),
    child: PlatformGlyph(
      kind.icon,
      color: kind.colorIn(context),
      size: size * 0.55,
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AmpedText.rem(
        1.15,
        weight: FontWeight.w600,
        color: context.amped.text,
      ),
    ),
  );
}

/// A kind of skin to start, with what it is. The classic one, which is
/// recommended, is outlined in its color.
class _NewSkin extends StatelessWidget {
  const _NewSkin({
    required this.kind,
    required this.title,
    required this.badge,
    required this.body,
    required this.onPressed,
  });

  final SkinKind kind;
  final String title;
  final String badge;
  final String body;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PlatformCard(
    margin: EdgeInsets.zero,
    color: context.amped.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: kind == SkinKind.classic
          ? BorderSide(color: kind.colorIn(context), width: 1.5)
          : BorderSide(color: context.amped.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: PlatformInkWell(
      onTap: onPressed,
      hoverColor: kind.colorIn(context).withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            _KindIcon(kind),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: AmpedText.rem(
                          1,
                          weight: FontWeight.w600,
                          color: context.amped.text,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: kind.colorIn(context).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          badge,
                          style: AmpedText.rem(
                            0.75,
                            color: kind.colorIn(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    body,
                    style: AmpedText.rem(0.85, color: context.amped.muted),
                  ),
                ],
              ),
            ),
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
              style: AmpedText.rem(0.85, color: context.amped.bad),
            ),
          ),
        if (skins.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.amped.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.amped.line),
            ),
            child: Column(
              spacing: 8,
              children: [
                PlatformGlyph(
                  Icons.history,
                  size: 32,
                  color: context.amped.accentSoftest,
                ),
                Text(
                  l10n.skinStudioWelcomeNoRecent,
                  textAlign: TextAlign.center,
                  style: AmpedText.rem(0.85, color: context.amped.muted),
                ),
              ],
            ),
          ),
        for (final skin in skins)
          PlatformListTile(
            key: ValueKey(skin.path),
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: _KindIcon(skin.kind, size: 32),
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
            textColor: gone.contains(skin.path) ? context.amped.muted : null,
            onTap: () => onOpen(skin),
            trailing: PlatformIconButton(
              tooltip: l10n.skinStudioWelcomeForget(skin.name),
              icon: const PlatformGlyph(Icons.close, size: 16),
              onPressed: () => onForget(skin),
            ),
          ),
      ],
    );
  }
}
