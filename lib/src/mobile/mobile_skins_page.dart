import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";

import "../dialogs/bug_report.dart";
import "mobile_files.dart";
import "mobile_shell.dart";

/// What the skin importer lets be picked: any file, as skins have no type of
/// their own to filter by. Each system wants that said its own way, Android
/// by MIME type and iOS by uniform type identifier.
@visibleForTesting
const anySkinFile = XTypeGroup(
  label: "skin",
  mimeTypes: ["*/*"],
  uniformTypeIdentifiers: ["public.item"],
);

/// Skins on a phone or tablet, on two tabs: the installed classic and Bamp
/// skins, to pick one, add one from a file or remove one, and the online
/// skin browser.
class MobileSkinsPage extends StatefulWidget {
  const MobileSkinsPage({required this.shell, this.library, super.key});

  final MobileShell shell;

  /// The online skin library; tests pass their own.
  final ArchiveSkinLibrary? library;

  @override
  State<MobileSkinsPage> createState() => _MobileSkinsPageState();
}

class _MobileSkinsPageState extends State<MobileSkinsPage> {
  bool _busy = false;

  SkinManager get _skins => widget.shell.skins;

  late final ArchiveSkinLibrary _library =
      widget.library ?? ArchiveSkinLibrary();

  /// Installs a skin from the online browser, saying so on screen when it
  /// fails: the browser's own word for it is a tooltip, which a finger
  /// doesn't see.
  Future<SkinInfo> _download(
    Uint8List bytes, {
    String? name,
    String? fileName,
    Uri? source,
  }) async {
    try {
      final info = await _skins.importArchive(
        bytes,
        name: name,
        fileName: fileName,
        source: source,
      );
      // The skin is in use now; say so, as the grid only shows a check.
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            platformSnackBar(
              widget.shell.localizations.skinBrowserApplied(info.name),
            ),
          );
      }
      return info;
    } on DesktopOnlySkinException {
      unawaited(_explainDesktopOnly());
      rethrow;
    } on SkinLoadException {
      // The browser says so itself.
      rethrow;
    } on Object {
      widget.shell.showMessage(widget.shell.localizations.mobileNotASkin);
      rethrow;
    }
  }

  Future<void> _reportSkin(String name, Uri? link) async {
    final text = widget.shell.localizations;
    if (!await BugReport.openForApp(
      locale: text.localeName,
      skin: (name: name, link: link),
    )) {
      widget.shell.showMessage(text.aboutReportBugFailed);
    }
  }

  Future<void> _loadFailed(String name) => showSkinLoadFailed(
    context,
    name,
    onReportBug: () => unawaited(_reportSkin(name, _skins.sourceOf(name))),
  );

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() => _run(() async {
    final text = widget.shell.localizations;
    try {
      final file = await openFile(acceptedTypeGroups: const [anySkinFile]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await _skins.importArchive(
        bytes,
        fileName: pickedSkinName(file.name, bytes),
      );
    } on DesktopOnlySkinException {
      // Not waited for: the import is over.
      unawaited(_explainDesktopOnly());
    } on SkinLoadException catch (error) {
      if (mounted) unawaited(_loadFailed(error.name));
    } on FormatException {
      widget.shell.showMessage(text.mobileNotASkin);
    } on Object catch (error) {
      Arcane.log(
        "Could not import the skin",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileSkinsPage",
      );
      widget.shell.showMessage(text.mobileImportFailed);
    }
  });

  Future<void> _explainDesktopOnly() async {
    if (!mounted) return;
    final text = widget.shell.localizations;
    await showPlatformDialog<void>(
      context: context,
      builder: (context) => PlatformDialog(
        title: Text(text.mobileSkinNeedsDesktopTitle),
        content: Text(text.mobileSkinNeedsDesktop),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(text.ok),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.shell.localizations;
    // The tabs, the search and the buttons are the platform's own.
    return PlatformLookPreview(
      child: PlatformTabController(
        length: 2,
        child: Builder(
          builder: (context) {
            final tabs = DefaultTabController.of(context);
            return PlatformScaffold(
              appBar: PlatformAppBar(
                title: Text(text.skins),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(kTextTabBarHeight),
                  child: ContentWidth(
                    child: PlatformTabBar(
                      tabs: [
                        PlatformTab(text: text.skinsInstalled),
                        PlatformTab(text: text.skinsOnline),
                      ],
                    ),
                  ),
                ),
              ),
              // Importing a file belongs to the installed skins.
              floatingActionButton: ListenableBuilder(
                listenable: tabs,
                builder: (context, _) => tabs.index == 0
                    ? PlatformFloatingButton(
                        onPressed: _busy ? null : () => unawaited(_import()),
                        icon: Icons.add,
                        label: text.mobileImportSkin,
                      )
                    : const SizedBox.shrink(),
              ),
              body: SafeArea(
                top: false,
                // A sideways swipe moves between the tabs, as a tap does.
                child: PlatformTabView(
                  children: [
                    _InstalledSkins(
                      shell: widget.shell,
                      busy: _busy,
                      run: _run,
                      loadFailed: _loadFailed,
                    ),
                    // Wider than a list: it is a grid of previews.
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: SkinBrowserPage(
                          library: _library,
                          install: _download,
                          onReportSkin: (name, link) =>
                              unawaited(_reportSkin(name, link)),
                          handheld: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The skins that are installed, to apply or delete.
class _InstalledSkins extends StatelessWidget {
  const _InstalledSkins({
    required this.shell,
    required this.busy,
    required this.run,
    required this.loadFailed,
  });

  /// Says that the skin [name] could not be loaded.
  final Future<void> Function(String name) loadFailed;

  final MobileShell shell;
  final bool busy;

  /// Runs [action] with the page marked busy.
  final Future<void> Function(Future<void> Function() action) run;

  @override
  Widget build(BuildContext context) {
    final manager = shell.skins;
    final text = shell.localizations;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) {
        final skins = manager.sortedSkins;
        return Column(
          children: [
            if (busy) const PlatformProgressBar(),
            Expanded(
              child: ContentWidthList(
                padding: const EdgeInsets.only(top: 12, bottom: 88),
                builder: (padding) => ListView.separated(
                  // Room for the last row above the button.
                  padding: padding,
                  // Without it the previews run into one another.
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemCount: skins.length,
                  itemBuilder: (context, index) {
                    final info = skins[index];
                    final active = info.name == manager.active.name;
                    return PlatformListTile(
                      key: ValueKey(info.name),
                      leading: _SkinThumbnail(info: info, skins: manager),
                      title: Text(info.name),
                      selected: active,
                      onTap: () => unawaited(
                        run(() async {
                          if (!await manager.apply(info)) {
                            await loadFailed(info.name);
                          }
                        }),
                      ),
                      trailing: info.isBundled
                          ? (active ? const PlatformGlyph(Icons.check) : null)
                          : PlatformIconButton(
                              tooltip: text.delete,
                              icon: const PlatformGlyph(Icons.delete_outline),
                              onPressed: () => unawaited(
                                run(() => manager.remove(info)),
                              ),
                            ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SkinThumbnail extends StatefulWidget {
  const _SkinThumbnail({required this.info, required this.skins});

  final SkinInfo info;
  final SkinManager skins;

  @override
  State<_SkinThumbnail> createState() => _SkinThumbnailState();
}

class _SkinThumbnailState extends State<_SkinThumbnail> {
  late final Future<ui.Image?> _preview = _load();

  Future<ui.Image?> _load() async {
    final registry = await SkinRegistry.load(
      await SkinManager.skinsDirectory(),
    );
    return SkinPreviewer(
      registry,
      SkinManager.defaultFormats,
    ).previewImage(widget.info);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 56,
      child: FutureBuilder<ui.Image?>(
        future: _preview,
        builder: (context, snapshot) => snapshot.data == null
            ? const PlatformGlyph(Icons.palette_outlined)
            : RawImage(image: snapshot.data, fit: BoxFit.contain),
      ),
    );
  }
}
