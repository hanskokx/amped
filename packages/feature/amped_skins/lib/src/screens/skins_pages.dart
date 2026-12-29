import "dart:async";
import "dart:ui" as ui;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/skins_preferences_host.dart";
import "../extensions/skin_views.dart";
import "../generated/skins_localizations.dart";
import "../preview/skin_previewer.dart";
import "skin_load_failed.dart";

/// The Installed page of the Preferences dialog, under Skins.
const PreferencesPage skinsInstalledPreferences = PreferencesPage(
  "skinsInstalled",
);

/// The Skins page of the Preferences dialog, which the installed and online pages are under.
const PreferencesPage skinsPreferences = PreferencesPage("skins");

/// The user-facing name of a skin's family, shown beside it in the list.
extension SkinFormatLabel on SkinFormat {
  String label(SkinsLocalizations l10n) => switch (this) {
    SkinFormat.classic => l10n.classicSkin,
    SkinFormat.wasabi => l10n.modernSkin,
    SkinFormat.bamp => l10n.bampSkin,
    SkinFormat.audacious => l10n.audaciousSkin,
  };
}

/// The Skins page as the Preferences dialog lists it.
PreferencesPageSpec skinsOverviewPageSpec({
  required SkinsPreferencesHost host,
  VoidCallback? onOpenStudio,
}) => PreferencesPageSpec(
  page: skinsPreferences,
  title: (localizations) => localizations.skins,
  icon: Icons.palette_outlined,
  builder: (context, {required active}) =>
      SkinsOverviewPage(host: host, onOpenStudio: onOpenStudio),
);

/// Preferences > Skins: the skin that is on, with a live preview of it, what
/// its author says of it and, for a modern skin, its options and color
/// themes. Picking another skin is the Installed page's work.
class SkinsOverviewPage extends StatefulWidget {
  const SkinsOverviewPage({required this.host, this.onOpenStudio, super.key});

  final SkinsPreferencesHost host;

  /// Opens the skin studio; its button is there when this is given.
  final VoidCallback? onOpenStudio;

  @override
  State<SkinsOverviewPage> createState() => _SkinsOverviewPageState();
}

class _SkinsOverviewPageState extends State<SkinsOverviewPage> {
  /// The active skin, loaded on its own while it is a modern one, to show
  /// and to set up.
  WasabiSkinPreviewController? _controller;

  SkinsPreferencesHost get host => widget.host;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// The loaded copy of [active] while it is a modern skin.
  WasabiSkinPreviewController? _controllerFor(SkinInfo active) {
    final current = _controller;
    if (!active.modern || active.directory == null) {
      _retire();
      return null;
    }
    if (current != null && current.name == active.name) return current;
    _retire();
    return _controller = previewControllerFor(host, active);
  }

  /// Lets go of the loaded skin once nothing shows it any more.
  void _retire() {
    final old = _controller;
    _controller = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SkinsLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = AppLocalizations.of(context);
          final l10n = SkinsLocalizations.of(context);
          return ListenableBuilder(
            listenable: host.skins,
            builder: (context, _) {
              final active = host.skins.active;
              final controller = _controllerFor(active);
              return PreferencesList(
                children: [
                  PreferencesPageHeader(
                    icon: Icons.palette_outlined,
                    text: localizations.skins,
                    hint: l10n.skinsSummaryHint,
                    trailing: switch (widget.onOpenStudio) {
                      final open? => PreferencesStudioButton(
                        label: localizations.skinStudioMenu,
                        icon: Icons.brush_outlined,
                        onPressed: open,
                      ),
                      null => null,
                    },
                  ),
                  const SizedBox(height: 16),
                  PreferencesGroup(
                    icon: Icons.palette_outlined,
                    title: l10n.skinsActiveSection,
                    child: _ActiveSkin(
                      host: host,
                      info: active,
                      controller: controller,
                    ),
                  ),
                  if (controller != null) ...[
                    const SizedBox(height: 16),
                    PreferencesGroup(
                      icon: Icons.tune,
                      title: l10n.modernSettings,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ModernSettingsTab(
                            host: host,
                            selected: active,
                            controller: controller,
                            showPreview: false,
                            fit: true,
                          ),
                          const PlatformDivider(height: 1),
                          ListenableBuilder(
                            listenable: controller,
                            builder: (context, _) => Padding(
                              padding: const EdgeInsets.all(12),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: PlatformFilledButton(
                                  onPressed: controller.changed
                                      ? () => unawaited(
                                          commitModernChanges(host, controller),
                                        )
                                      : null,
                                  child: Text(l10n.applyAction),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// The active skin's preview with what is known of it beside it, or above it
/// when there is not the room: its name and kind, who made it and which
/// version, and the comments they wrote.
class _ActiveSkin extends StatelessWidget {
  const _ActiveSkin({
    required this.host,
    required this.info,
    required this.controller,
  });

  final SkinsPreferencesHost host;
  final SkinInfo info;
  final WasabiSkinPreviewController? controller;

  @override
  Widget build(BuildContext context) {
    final preview = SizedBox(
      width: 300,
      height: 280,
      child: SkinPreview(
        previewer: host.previewer,
        info: info,
        controller: controller,
        showComments: false,
        enlargeable: true,
      ),
    );
    final controller_ = controller;
    final details = controller_ == null
        ? _SkinDetails(host: host, info: info, fields: const {})
        : ListenableBuilder(
            listenable: controller_,
            builder: (context, _) => _SkinDetails(
              host: host,
              info: info,
              fields: controller_.skin?.info ?? const {},
            ),
          );
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 600;
        return Padding(
          padding: const EdgeInsets.all(4),
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: preview),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: details,
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    preview,
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: details,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

/// What a skin says of itself: its name, its kind, and the author, version,
/// homepage and comments its description gives, where it gives them.
class _SkinDetails extends StatelessWidget {
  const _SkinDetails({
    required this.host,
    required this.info,
    required this.fields,
  });

  final SkinsPreferencesHost host;
  final SkinInfo info;

  /// The skin's own `<skininfo>` fields.
  final Map<String, String> fields;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    final theme = Theme.of(context);
    String? field(String key) {
      final text = fields[key]?.trim();
      return text == null || text.isEmpty ? null : text;
    }

    final author = field("author");
    final version = field("version");
    final homepage = field("homepage");
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(info.name, style: theme.textTheme.titleMedium),
        const SizedBox(height: 2),
        Text(
          info.format.label(l10n),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
        ),
        if (author != null) ...[
          const SizedBox(height: 8),
          Text(l10n.skinAuthor(author)),
        ],
        if (version != null) Text(l10n.skinVersion(version)),
        if (homepage != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: PlatformSelectableText(
              homepage,
              style: theme.textTheme.bodySmall,
            ),
          ),
        SkinComments(comment: field("comment"), collapsible: false),
        if (!info.isBundled)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PlatformTextButton(
              onPressed: () => host.reportSkin(
                info.name,
                link: host.skins.sourceOf(info.name),
              ),
              child: Text(l10n.skinReportBroken),
            ),
          ),
      ],
    );
  }
}

/// The modern skin [selected] loaded on its own, to preview and to set up
/// without putting it on. The caller disposes it.
WasabiSkinPreviewController previewControllerFor(
  SkinsPreferencesHost host,
  SkinInfo selected,
) {
  final name = selected.name;
  final colorThemes = host.skins.colorThemes;
  return WasabiSkinPreviewController(
    directory: selected.directory!,
    name: name,
    title: "Amped",
    storage: host.wasabiStorage,
    settings: () async => (
      await colorThemes.savedTheme(name),
      await colorThemes.savedCustomThemes(name),
    ),
  );
}

/// Keeps what was changed in [controller]'s skin: its options (shown on the
/// skin that is on, if this is it) and its color themes.
Future<void> commitModernChanges(
  SkinsPreferencesHost host,
  WasabiSkinPreviewController? controller,
) async {
  final skin = controller?.skin;
  if (controller == null || skin == null || !controller.changed) return;
  // The skin that is on takes the new options too.
  final live = host.scripts;
  if (live != null && host.skins.active.name == controller.name) {
    for (final MapEntry(:key, :value) in controller.pendingOptions.entries) {
      live.setConfigAttribute(key, value);
    }
  }
  controller.commitOptions();
  if (controller.themeDirty) {
    await host.skins.saveColorThemes(
      controller.name,
      theme: skin.colorThemes.current?.name,
      customs: controller.customThemes,
    );
    controller.markThemesSaved();
  }
}

/// Preferences > Skins > Browser: the skins, and a preview of the one
/// selected. Selecting a skin only previews it; Apply and OK put it on,
/// Cancel leaves the skin as it was. For a modern skin a second tab has
/// its options and color themes, which can be set before the skin is on:
/// the color theme is kept when the skin is applied, and options are kept
/// as they are changed.
/// The Installed page as the Preferences dialog lists it.
PreferencesPageSpec skinsBrowserPageSpec({
  required SkinsPreferencesHost host,
  required Future<void> Function() onAddSkin,
  VoidCallback? onOpenStudio,
}) => PreferencesPageSpec(
  page: skinsInstalledPreferences,
  title: (localizations) => localizations.skinsInstalled,
  icon: Icons.inventory_2_outlined,
  builder: (context, {required active}) => PreferencesColumn(
    child: SkinsBrowserPage(
      host: host,
      onAddSkin: onAddSkin,
      onOpenStudio: onOpenStudio,
    ),
  ),
);

class SkinsBrowserPage extends StatefulWidget {
  const SkinsBrowserPage({
    required this.host,
    required this.onAddSkin,
    this.onOpenStudio,
    super.key,
  });

  final SkinsPreferencesHost host;

  /// Opens the skin studio; its button is there when this is given.
  final VoidCallback? onOpenStudio;

  /// What the drop target does when tapped: lets the user pick skins to
  /// add. The place for another source of skins, such as an online skin
  /// browser.
  final Future<void> Function() onAddSkin;

  @override
  State<SkinsBrowserPage> createState() => _SkinsBrowserPageState();
}

/// Stands in for the settings of a skin that has none.
final ValueNotifier<int> _noChanges = ValueNotifier(0);

class _SkinsBrowserPageState extends State<SkinsBrowserPage>
    with SingleTickerProviderStateMixin {
  /// The Skins and Skin Settings tabs.
  late final TabController _tabs = TabController(length: 2, vsync: this);

  /// The name of the skin picked in the list, or null for the active one.
  String? _picked;

  /// The skin that was active when the list last changed, to start over
  /// from it when another skin becomes active (one was added).
  String? _lastActive;

  /// The selected modern skin, loaded on its own to preview and set up.
  WasabiSkinPreviewController? _controller;

  SkinsPreferencesHost get host => widget.host;

  @override
  void dispose() {
    _tabs.dispose();
    _controller?.dispose();
    super.dispose();
  }

  /// The loaded copy of [selected] while it is a modern skin, made when it
  /// is picked.
  WasabiSkinPreviewController? _controllerFor(SkinInfo selected) {
    final current = _controller;
    if (!selected.modern || selected.directory == null) {
      _retire();
      return null;
    }
    if (current != null && current.name == selected.name) return current;
    _retire();
    return _controller = previewControllerFor(host, selected);
  }

  /// Lets go of the loaded skin once nothing shows it any more.
  void _retire() {
    final old = _controller;
    _controller = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  /// Puts [selected] on, with the options and color theme chosen for it.
  Future<void> _apply(SkinInfo selected) async {
    await commitModernChanges(host, _controller);
    if (await host.skins.apply(selected) || !mounted) return;
    await showSkinLoadFailed(
      context,
      selected.name,
      onReportBug: () => _report(selected.name),
    );
  }

  void _report(String name) =>
      host.reportSkin(name, link: host.skins.sourceOf(name));

  void _close() => host.close();

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SkinsLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = AppLocalizations.of(context);
          final l10n = SkinsLocalizations.of(context);
          return ListenableBuilder(
            listenable: host.skins,
            builder: (context, _) {
              final active = host.skins.active;
              if (_lastActive != active.name) {
                _lastActive = active.name;
                _picked = null;
              }
              final selected =
                  host.skins.skins
                      .where((s) => s.name == _picked)
                      .firstOrNull ??
                  active;
              final controller = _controllerFor(selected);
              if (controller == null && _tabs.index == 1) {
                // Back to the skins, from the settings of the skin before.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _tabs.index = 0;
                });
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: PreferencesPageHeader(
                      icon: Icons.inventory_2_outlined,
                      text: localizations.skinsInstalled,
                      hint: l10n.skinsInstalledHint,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: PlatformCard(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            PlatformTabBar(
                              controller: _tabs,
                              tabs: [
                                PlatformTab(text: localizations.skins),
                                // Only a modern skin has settings.
                                PlatformTab(
                                  text: l10n.modernSettings,
                                  enabled: controller != null,
                                ),
                              ],
                            ),
                            Expanded(
                              child: PlatformTabView(
                                controller: _tabs,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  SkinListTab(
                                    host: host,
                                    selected: selected,
                                    controller: controller,
                                    onPick: (info) =>
                                        setState(() => _picked = info.name),
                                  ),
                                  controller == null
                                      ? const SizedBox.shrink()
                                      : ModernSettingsTab(
                                          host: host,
                                          selected: selected,
                                          controller: controller,
                                        ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const PlatformDivider(height: 1),
                  ListenableBuilder(
                    listenable: controller ?? _noChanges,
                    builder: (context, _) => Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                PlatformTooltip(
                                  message: l10n.skinInstallHint,
                                  child: PreferencesStudioButton(
                                    label: l10n.skinImport,
                                    icon: Icons.add,
                                    onPressed: () =>
                                        unawaited(widget.onAddSkin()),
                                  ),
                                ),
                                if (widget.onOpenStudio case final open?)
                                  PreferencesStudioButton(
                                    label: localizations.skinStudioMenu,
                                    icon: Icons.brush_outlined,
                                    onPressed: open,
                                  ),
                                // A skin that ships with the app is reported
                                // as any bug is.
                                if (!selected.isBundled)
                                  PlatformTextButton(
                                    onPressed: () => _report(selected.name),
                                    child: Text(l10n.skinReportBroken),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          PlatformFilledButton(
                            onPressed: () {
                              unawaited(_apply(selected));
                              _close();
                            },
                            child: Text(localizations.ok),
                          ),
                          const SizedBox(width: 8),
                          PlatformOutlinedButton(
                            onPressed: _close,
                            child: Text(localizations.cancel),
                          ),
                          const SizedBox(width: 8),
                          PlatformOutlinedButton(
                            onPressed:
                                selected.name == active.name &&
                                    !(controller?.changed ?? false)
                                ? null
                                : () => unawaited(_apply(selected)),
                            child: Text(l10n.applyAction),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// The skins to choose from, with the drop target above them and the
/// preview of the selected one beside them.
class SkinListTab extends StatefulWidget {
  const SkinListTab({
    required this.host,
    required this.selected,
    required this.controller,
    required this.onPick,
    super.key,
  });

  final SkinsPreferencesHost host;
  final SkinInfo selected;

  /// The selected skin loaded on its own, when it is a modern one.
  final WasabiSkinPreviewController? controller;
  final ValueChanged<SkinInfo> onPick;

  @override
  State<SkinListTab> createState() => _SkinListTabState();
}

class _SkinListTabState extends State<SkinListTab> {
  /// The skin whose remove button was pressed and awaits confirmation.
  String? _confirming;

  SkinsPreferencesHost get host => widget.host;

  Future<void> _remove(SkinInfo info) async {
    setState(() => _confirming = null);
    await host.skins.remove(info);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = SkinsLocalizations.of(context);
    final active = host.skins.active;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlatformCheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.skinRandomOnTrack),
          value: host.skins.randomOnTrack,
          // Nothing to pick from with only one skin.
          onChanged: host.skins.skins.length > 1
              ? (value) => unawaited(host.skins.setRandomOnTrack(value!))
              : null,
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: InkClip(
                  child: ListView(
                    children: [
                      for (final info in host.skins.sortedSkins)
                        PlatformListTile(
                          dense: true,
                          selected: info.name == widget.selected.name,
                          title: Text(info.name),
                          subtitle: Text(info.format.label(l10n)),
                          leading: info.name == active.name
                              ? const PlatformGlyph(Icons.check, size: 18)
                              : const SizedBox(width: 18),
                          onTap: () => widget.onPick(info),
                          // Removing asks for confirmation in place.
                          trailing: info.isBundled
                              ? null
                              : _confirming == info.name
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PlatformTextButton(
                                      onPressed: () =>
                                          setState(() => _confirming = null),
                                      child: Text(localizations.cancel),
                                    ),
                                    PlatformFilledButton(
                                      onPressed: () => unawaited(_remove(info)),
                                      child: Text(localizations.removeAction),
                                    ),
                                  ],
                                )
                              : PlatformIconButton(
                                  icon: const PlatformGlyph(
                                    Icons.delete_outline,
                                    size: 18,
                                  ),
                                  onPressed: () =>
                                      setState(() => _confirming = info.name),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
              const PlatformVerticalDivider(width: 1),
              SizedBox(
                width: 300,
                child: SkinPreview(
                  previewer: host.previewer,
                  info: widget.selected,
                  controller: widget.controller,
                  enlargeable: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The preview panel: the skin [info] loaded without putting the skin on. A
/// classic skin is the picture the file manager previews show; a modern skin
/// is [controller]'s copy, run on its own with its equalizer and playlist
/// editor.
class SkinPreview extends StatefulWidget {
  const SkinPreview({
    required this.previewer,
    required this.info,
    this.controller,
    this.showComments = true,
    this.enlargeable = false,
    super.key,
  });

  final SkinPreviewer previewer;
  final SkinInfo info;
  final WasabiSkinPreviewController? controller;

  /// Whether the author's comments are shown under the preview, for a page
  /// that shows them elsewhere to leave out.
  final bool showComments;

  /// Whether a click on the preview opens it large.
  final bool enlargeable;

  @override
  State<SkinPreview> createState() => _SkinPreviewState();
}

class _SkinPreviewState extends State<SkinPreview> {
  /// The picture of a classic skin; a modern skin is run instead.
  late Future<ui.Image?> _image = widget.previewer.previewImage(widget.info);

  @override
  void didUpdateWidget(SkinPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.info.name != widget.info.name && !widget.info.modern) {
      _image = widget.previewer.previewImage(widget.info);
    }
  }

  void _enlarge() {
    unawaited(
      showPlatformDialog<void>(
        context: context,
        builder: (context) => PlatformDialog(
          insetPadding: const EdgeInsets.all(16),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
              child: AbsorbPointer(
                child: Localizations.override(
                  context: context,
                  delegates: const [SkinsLocalizations.delegate],
                  child: SkinPreview(
                    previewer: widget.previewer,
                    info: widget.info,
                    controller: widget.controller,
                    showComments: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = widget.controller;
    final noPreview = Center(
      child: Text(
        l10n.skinNoPreview,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall,
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Enlargeable(
              onTap: widget.enlargeable ? _enlarge : null,
              label: l10n.skinPreviewEnlarge,
              child: controller != null
                  ? ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) => controller.failed
                          ? noPreview
                          : WasabiSkinPreview(controller: controller),
                    )
                  : FutureBuilder<ui.Image?>(
                      future: _image,
                      builder: (context, snapshot) {
                        final image = snapshot.data;
                        if (image == null) {
                          return snapshot.connectionState ==
                                  ConnectionState.done
                              ? noPreview
                              : const SizedBox.shrink();
                        }
                        return RawImage(
                          image: image,
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.medium,
                        );
                      },
                    ),
            ),
          ),
          if (controller != null && widget.showComments)
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) =>
                  SkinComments(comment: controller.skin?.info["comment"]),
            ),
        ],
      ),
    );
  }
}

/// A preview that opens large when clicked. The picture itself takes no
/// clicks then, so all of it is the way in.
class _Enlargeable extends StatelessWidget {
  const _Enlargeable({
    required this.onTap,
    required this.label,
    required this.child,
  });

  final VoidCallback? onTap;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return PlatformTooltip(
      message: label,
      child: PlatformInkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.zoomIn,
        child: AbsorbPointer(child: child),
      ),
    );
  }
}

/// The comments the skin's author wrote (a modern skin's `<comment>`), below
/// its preview. Nothing shows when there are none.
class SkinComments extends StatefulWidget {
  const SkinComments({
    required this.comment,
    this.collapsible = true,
    super.key,
  });

  final String? comment;

  /// Whether the heading folds the text away; a page with room for it keeps
  /// it open.
  final bool collapsible;

  @override
  State<SkinComments> createState() => _SkinCommentsState();
}

class _SkinCommentsState extends State<SkinComments> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final text = widget.comment?.trim();
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    final l10n = SkinsLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PlatformInkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.collapsible
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.skinComments,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    if (widget.collapsible)
                      PlatformGlyph(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                      ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: PlatformSelectableText(
                    text,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The settings of the selected modern skin, with its preview: the options
/// its scripts offer and its color themes. They can be set before the skin
/// is on, and take effect with Apply or OK.
class ModernSettingsTab extends StatelessWidget {
  const ModernSettingsTab({
    required this.host,
    required this.selected,
    required this.controller,
    this.showPreview = true,
    this.fit = false,
    super.key,
  });

  final SkinsPreferencesHost host;
  final SkinInfo selected;
  final WasabiSkinPreviewController controller;

  /// Whether the skin's preview is shown beside its settings; a page that
  /// shows the preview elsewhere leaves it out.
  final bool showPreview;

  /// Whether the panel is as high as the options are, not a height of its
  /// own with a scroll inside. The color themes and the windows, which need
  /// a height to lay out in, keep one.
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.failed) {
          final message = Center(child: Text(l10n.skinNoPreview));
          return fit ? SizedBox(height: 120, child: message) : message;
        }
        if (!controller.loaded) {
          const waiting = Center(child: PlatformProgressRing());
          return fit ? const SizedBox(height: 120, child: waiting) : waiting;
        }
        // The panels the skin brings of its own (Resin's "Color and
        // Opacity") are listed when it has any.
        final windows = controller.skin!.extraContainers.isNotEmpty;
        if (fit) {
          return _FittedSettings(
            host: host,
            selected: selected,
            controller: controller,
            windows: windows,
          );
        }
        return Row(
          children: [
            Expanded(
              child: PlatformTabController(
                length: windows ? 3 : 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlatformTabBar(
                      tabs: [
                        PlatformTab(text: l10n.modernSettingsOptions),
                        PlatformTab(text: l10n.modernSettingsColorThemes),
                        if (windows)
                          PlatformTab(text: l10n.modernSettingsWindows),
                      ],
                    ),
                    Expanded(
                      child: PlatformTabView(
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          ModernOptionsTab(
                            controller: controller,
                            optionLabel: host.optionLabel,
                          ),
                          ColorThemesTab(controller: controller),
                          if (windows)
                            ModernWindowsTab(
                              host: host,
                              selected: selected,
                              controller: controller,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (showPreview) ...[
              const PlatformVerticalDivider(width: 1),
              SizedBox(
                width: 300,
                child: SkinPreview(
                  previewer: host.previewer,
                  info: selected,
                  controller: controller,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A modern skin's settings in [ModernSettingsTab]'s fit mode: the tabs over
/// the one chosen, which is as high as its options. The color themes and the
/// windows are laid out in a height of their own.
class _FittedSettings extends StatelessWidget {
  const _FittedSettings({
    required this.host,
    required this.selected,
    required this.controller,
    required this.windows,
  });

  final SkinsPreferencesHost host;
  final SkinInfo selected;
  final WasabiSkinPreviewController controller;
  final bool windows;

  /// The height the color themes and the windows have.
  static const double _boundedHeight = 340;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    return PlatformTabController(
      length: windows ? 3 : 2,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PlatformTabBar(
                tabs: [
                  PlatformTab(text: l10n.modernSettingsOptions),
                  PlatformTab(text: l10n.modernSettingsColorThemes),
                  if (windows) PlatformTab(text: l10n.modernSettingsWindows),
                ],
              ),
              ListenableBuilder(
                listenable: tabs,
                builder: (context, _) => switch (tabs.index) {
                  0 => ModernOptionsTab(
                    controller: controller,
                    optionLabel: host.optionLabel,
                    shrinkWrap: true,
                  ),
                  1 => SizedBox(
                    height: _boundedHeight,
                    child: ColorThemesTab(controller: controller),
                  ),
                  _ => SizedBox(
                    height: _boundedHeight,
                    child: ModernWindowsTab(
                      host: host,
                      selected: selected,
                      controller: controller,
                    ),
                  ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The options the modern skin's scripts offer (Amped Modern's
/// config > options), as check boxes. Changes are kept, and shown on the
/// skin that is on, when Apply or OK is pressed.
class ModernOptionsTab extends StatelessWidget {
  const ModernOptionsTab({
    required this.controller,
    required this.optionLabel,
    this.shrinkWrap = false,
    super.key,
  });

  final WasabiSkinPreviewController controller;

  /// Whether the list is only as high as its options, for a page that
  /// scrolls as a whole.
  final bool shrinkWrap;

  /// A skin option's label as the app shows it.
  final String Function(String label) optionLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final options = controller.options;
        final switches = controller.switches;
        if (options.isEmpty && switches.isEmpty) {
          final none = Center(
            child: Text(l10n.modernSettingsNoOptions),
          );
          return shrinkWrap
              ? Padding(padding: const EdgeInsets.all(24), child: none)
              : none;
        }
        return InkClip(
          child: ListView(
            shrinkWrap: shrinkWrap,
            physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.all(12),
            children: [
              for (final option in options)
                SkinOptionTile(
                  option: option,
                  onToggle: controller.toggleOption,
                  optionLabel: optionLabel,
                ),
              if (options.isNotEmpty && switches.isNotEmpty)
                const PlatformDivider(),
              if (switches.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    l10n.modernSettingsSkinOptions,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              for (final option in switches)
                SkinOptionTile(
                  option: option,
                  onToggle: controller.toggleOption,
                  optionLabel: optionLabel,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The windows the skin brings of its own, which open and close like the
/// player's. They belong to the skin that is on, so they can be opened here
/// only for that one.
class ModernWindowsTab extends StatelessWidget {
  const ModernWindowsTab({
    required this.host,
    required this.selected,
    required this.controller,
    super.key,
  });

  final SkinsPreferencesHost host;
  final SkinInfo selected;
  final WasabiSkinPreviewController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    final active = host.skins.active.name == selected.name;
    final extras =
        controller.skin?.extraContainers ?? const <WasabiContainer>[];
    final names = {
      for (final container in extras) container.id: container.name,
    };
    return ListenableBuilder(
      listenable: host,
      builder: (context, _) {
        final windows = host.skin.windows;
        return InkClip(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  active ? l10n.skinWindowsHint : l10n.skinWindowsHintInactive,
                ),
              ),
              if (active)
                for (final (window, container) in windows)
                  PlatformSwitchListTile(
                    dense: true,
                    title: Text(
                      container.name.trim().isEmpty
                          ? container.id
                          : container.name.trim(),
                    ),
                    value: host.isOpen(window),
                    onChanged: (open) => host.setOpen(window, open),
                  )
              else
                for (final name in names.values)
                  PlatformListTile(
                    dense: true,
                    enabled: false,
                    title: Text(name.trim().isEmpty ? "—" : name.trim()),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// One option of a modern skin: a check box, or a group of options.
class SkinOptionTile extends StatelessWidget {
  const SkinOptionTile({
    required this.option,
    required this.onToggle,
    required this.optionLabel,
    super.key,
  });

  final WasabiSkinOption option;
  final void Function(WasabiSkinOption option) onToggle;
  final String Function(String label) optionLabel;

  @override
  Widget build(BuildContext context) {
    if (option.separator) return const PlatformDivider();
    // Skins name their pages after the player; this one is Amped.
    final label = optionLabel(
      option.label.split("\t").first,
    );
    final children = option.children;
    if (children != null) {
      return PlatformExpansionTile(
        initiallyExpanded: true,
        dense: true,
        title: Text(label),
        children: [
          for (final child in children)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: SkinOptionTile(
                option: child,
                onToggle: onToggle,
                optionLabel: optionLabel,
              ),
            ),
        ],
      );
    }
    return PlatformCheckboxListTile(
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      value: option.checked,
      title: Text(label),
      onChanged: (_) => onToggle(option),
    );
  }
}

/// The color themes of the skin of [controller]: selecting one previews it;
/// the skin is put on with it when Apply or OK is pressed. Any theme can be
/// cloned into one of the user's own, which can be edited and deleted.
class ColorThemesTab extends StatefulWidget {
  const ColorThemesTab({required this.controller, super.key});

  final WasabiSkinPreviewController controller;

  @override
  State<ColorThemesTab> createState() => _ColorThemesTabState();
}

class _ColorThemesTabState extends State<ColorThemesTab> {
  WasabiColorThemes get _themes => widget.controller.skin!.colorThemes;

  Future<void> _clone(WasabiGammaSet source) async {
    final l10n = SkinsLocalizations.of(context);
    final name = await showPlatformDialog<String>(
      context: context,
      builder: (context) => ThemeNameDialog(
        title: l10n.colorThemeClone,
        label: l10n.colorThemeNewName,
        initial: _freeName(
          "${source.name} (${l10n.colorThemeCustom})",
        ),
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final clone = source.cloneAs(_freeName(name.trim()));
    _themes.add(clone);
    await _themes.select(clone.name);
  }

  /// [name], or a variant of it that no theme has.
  String _freeName(String name) {
    var candidate = name;
    for (var n = 2; _themes.named(candidate) != null; n++) {
      candidate = "$name $n";
    }
    return candidate;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final names = _themes.names;
        if (names.isEmpty) {
          return Center(child: Text(l10n.colorThemeNoThemes));
        }
        final current = _themes.current;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InkClip(
                child: ListView(
                  children: [
                    for (final name in names)
                      ColorThemeTile(
                        name: name,
                        custom: _themes.named(name)!.custom,
                        selected: name == current?.name,
                        onTap: () => unawaited(_themes.select(name)),
                        onClone: () => unawaited(_clone(_themes.named(name)!)),
                        onDelete: () => unawaited(_themes.remove(name)),
                      ),
                  ],
                ),
              ),
            ),
            if (current != null && current.custom) ...[
              const PlatformDivider(height: 1),
              ThemeEditor(
                key: ValueKey(current.name),
                set: current,
                onChanged: () => unawaited(_themes.reapply()),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A color theme in the list; while the pointer is over it, buttons clone
/// it and, for the user's own, delete it.
class ColorThemeTile extends StatefulWidget {
  const ColorThemeTile({
    required this.name,
    required this.custom,
    required this.selected,
    required this.onTap,
    required this.onClone,
    required this.onDelete,
    super.key,
  });

  final String name;
  final bool custom;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onClone;
  final VoidCallback onDelete;

  @override
  State<ColorThemeTile> createState() => _ColorThemeTileState();
}

class _ColorThemeTileState extends State<ColorThemeTile> {
  static const double _minWidthForButtons = 200;

  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = SkinsLocalizations.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      // The buttons need room; in a tile narrower than that (a dialog
      // that is still opening) they would fill it, which a ListTile
      // refuses.
      child: LayoutBuilder(
        builder: (context, constraints) => PlatformListTile(
          dense: true,
          selected: widget.selected,
          title: Text(widget.name),
          subtitle: widget.custom ? Text(l10n.colorThemeCustom) : null,
          onTap: widget.onTap,
          trailing: _hovering && constraints.maxWidth >= _minWidthForButtons
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PlatformIconButton(
                      tooltip: l10n.colorThemeClone,
                      icon: const PlatformGlyph(Icons.copy_outlined, size: 18),
                      onPressed: widget.onClone,
                    ),
                    if (widget.custom)
                      PlatformIconButton(
                        tooltip: localizations.delete,
                        icon: const PlatformGlyph(
                          Icons.delete_outline,
                          size: 18,
                        ),
                        onPressed: widget.onDelete,
                      ),
                  ],
                )
              : null,
        ),
      ),
    );
  }
}

/// Asks for the name of a new color theme.
class ThemeNameDialog extends StatefulWidget {
  const ThemeNameDialog({
    required this.title,
    required this.label,
    required this.initial,
    super.key,
  });

  final String title;
  final String label;
  final String initial;

  @override
  State<ThemeNameDialog> createState() => _ThemeNameDialogState();
}

class _ThemeNameDialogState extends State<ThemeNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return PlatformDialog(
      title: Text(widget.title),
      content: PlatformTextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localizations.cancel),
        ),
        PlatformDialogButton(
          primary: true,
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(localizations.ok),
        ),
      ],
    );
  }
}

/// Edits what the custom theme [set] does to all of the skin: the
/// `General` gamma group, which adds to every other group.
class ThemeEditor extends StatefulWidget {
  const ThemeEditor({required this.set, required this.onChanged, super.key});

  final WasabiGammaSet set;

  /// Called once an edit is done, after [set] has changed.
  final VoidCallback onChanged;

  @override
  State<ThemeEditor> createState() => _ThemeEditorState();
}

class _ThemeEditorState extends State<ThemeEditor> {
  late WasabiGammaGroup _group = widget.set.general;

  /// Shows [group] while a slider is dragged.
  void _show(WasabiGammaGroup group) => setState(() => _group = group);

  /// Keeps [group] in the theme.
  void _commit(WasabiGammaGroup group) {
    setState(() => _group = group);
    widget.set.general = group;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinsLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ThemeChannelSlider(
            label: l10n.colorThemeRed,
            value: _group.red,
            onChanged: (value) => _show(_group.copyWith(red: value)),
            onChangeEnd: (value) => _commit(_group.copyWith(red: value)),
          ),
          ThemeChannelSlider(
            label: l10n.colorThemeGreen,
            value: _group.green,
            onChanged: (value) => _show(_group.copyWith(green: value)),
            onChangeEnd: (value) => _commit(_group.copyWith(green: value)),
          ),
          ThemeChannelSlider(
            label: l10n.colorThemeBlue,
            value: _group.blue,
            onChanged: (value) => _show(_group.copyWith(blue: value)),
            onChangeEnd: (value) => _commit(_group.copyWith(blue: value)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(l10n.colorThemeGray),
              const SizedBox(width: 12),
              Expanded(
                child: PlatformDropdownButton<int>(
                  value: _group.gray.clamp(0, 2),
                  isDense: true,
                  isExpanded: true,
                  items: [
                    PlatformDropdownMenuItem(
                      value: 0,
                      child: Text(l10n.colorThemeGrayNone),
                    ),
                    PlatformDropdownMenuItem(
                      value: 1,
                      child: Text(l10n.colorThemeGrayBrightest),
                    ),
                    PlatformDropdownMenuItem(
                      value: 2,
                      child: Text(l10n.colorThemeGrayAverage),
                    ),
                  ],
                  onChanged: (value) =>
                      _commit(_group.copyWith(gray: value ?? 0)),
                ),
              ),
              const SizedBox(width: 16),
              PlatformFilterChip(
                label: Text(l10n.colorThemeBoost),
                selected: _group.boost,
                onSelected: (value) => _commit(_group.copyWith(boost: value)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A slider for one channel of a color theme, from -4096 to 4096.
class ThemeChannelSlider extends StatelessWidget {
  const ThemeChannelSlider({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
    super.key,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          SizedBox(width: 56, child: Text(label)),
          Expanded(
            child: PlatformSliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 7,
                ),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 14,
                ),
              ),
              child: PlatformSlider(
                min: -4096,
                max: 4096,
                value: value.clamp(-4096, 4096).toDouble(),
                onChanged: (v) => onChanged(v.round()),
                onChangeEnd: (v) => onChangeEnd(v.round()),
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              "$value",
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
