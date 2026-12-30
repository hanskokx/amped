import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "../dialogs/artwork_page.dart";
import "../dialogs/dialog_theme.dart";
import "../main_window/presets_window.dart";
import "amped_shell.dart";
import "dialog_manager.dart";
import "library_content.dart";

/// The contents of a native-framed dialog window.
class DialogWindowContent extends StatelessWidget {
  const DialogWindowContent({
    required this.shell,
    required this.dialog,
    super.key,
  });

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final spec = shell.dialogRegistry.specOf(dialog);
    final body = spec.body(shell, dialog);
    if (!spec.themed) return body;
    if (!spec.skinned) {
      return AppearanceScope(
        appearance: Injector.instance<AppearanceService>(),
        builder: (_, light, dark, mode) => _DialogApp(
          localizations: localizations,
          theme: light,
          darkTheme: dark,
          themeMode: mode,
          skinned: false,
          // The window's glass shows through behind the sidebar.
          seeThrough: dialog == AmpedDialog.preferences && hasSidebarGlass(),
          body: body,
        ),
      );
    }
    // A skinned dialog sits in the skin's frame and wears its colors.
    return ListenableBuilder(
      listenable: Listenable.merge([
        shell,
        ?shell.skin.wasabi?.colorThemes,
      ]),
      builder: (context, _) => _DialogApp(
        localizations: localizations,
        theme: skinThemeOf(shell),
        skinned: true,
        body: body,
      ),
    );
  }

  /// [skinTheme] for the active skin, whose list colors a modern skin's color
  /// theme changes.
  static ThemeData skinThemeOf(AmpedShell shell) {
    final colors = LibraryContent.colorsFor(
      shell,
      shell.skins.current.classicData,
    );
    final modern = shell.skin.wasabi;
    return skinTheme(
      skinName: shell.skins.active.name,
      colors: colors,
      modernAccent: modern?.accentColor,
      artworkAccent: modern == null
          ? shell.skins.current.classicData.artworkAccent
          : null,
    );
  }
}

/// A dialog's [body] as an app of its own: the dialog window has no app above
/// it.
class _DialogApp extends StatelessWidget {
  const _DialogApp({
    required this.localizations,
    required this.theme,
    required this.skinned,
    required this.body,
    this.darkTheme,
    this.themeMode,
    this.seeThrough = false,
  });

  final AppLocalizations localizations;
  final ThemeData theme;
  final ThemeData? darkTheme;
  final ThemeMode? themeMode;
  final bool skinned;
  final Widget body;
  final bool seeThrough;

  @override
  Widget build(BuildContext context) => PlatformApp(
    debugShowCheckedModeBanner: false,
    locale: Locale(localizations.localeName),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    theme: theme,
    darkTheme: darkTheme,
    themeMode: themeMode,
    home: PlatformScaffold(
      backgroundColor: skinned || seeThrough ? const Color(0x00000000) : null,
      body: body,
    ),
  );
}

/// The title of a skinned dialog, given the width of its frame.
typedef SkinnedTitle = String Function(
  AmpedShell shell,
  AppLocalizations text,
  double width,
);

/// The contents of a skinned dialog, in the skin it is drawn in.
typedef SkinnedChild = Widget Function(
  AmpedShell shell,
  ClassicSkinData skin,
  VoidCallback close,
);

/// A skinned dialog in the skin's frame (`gen.bmp`), with the skin's colours,
/// without the OS title bar.
class SkinnedDialog extends StatelessWidget {
  const SkinnedDialog({
    required this.shell,
    required this.dialog,
    required this.title,
    required this.child,
    super.key,
  });

  final AmpedShell shell;
  final AmpedDialog dialog;
  final SkinnedTitle title;
  final SkinnedChild child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) => _SkinnedDialogFrame(
        shell: shell,
        dialog: dialog,
        title: title,
        child: child,
      ),
    );
  }
}

/// The Presets window, or the one that picks the preset to load at start.
class PresetsDialog extends StatelessWidget {
  const PresetsDialog(this.shell, this.dialog, {super.key});

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) => SkinnedDialog(
    shell: shell,
    dialog: dialog,
    title: (shell, text, _) => shell.presetsAutoLoad
        ? text.ampedAutoLoadPresetsTitle
        : text.ampedPresetsTitle,
    child: (shell, skin, close) => PresetsWindow(
      key: ValueKey(shell.presetsAutoLoad),
      mode: shell.presetsMode,
      skin: skin,
      autoLoad: shell.presetsAutoLoad,
      player: shell.player,
      onClose: close,
    ),
  );
}

/// Jump to file (J): searches the playlist.
class SearchPlaylistDialog extends StatelessWidget {
  const SearchPlaylistDialog(this.shell, this.dialog, {super.key});

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) => SkinnedDialog(
    shell: shell,
    dialog: dialog,
    title: (_, text, _) => text.jumpToFileTitle,
    child: (shell, skin, close) => PlaylistSearchFlow(
      playlist: shell.player.playlist,
      skin: skin,
      onPlay: (index) => unawaited(shell.player.playIndex(index)),
      onClose: close,
    ),
  );
}

/// A picture from the Media Library.
class ArtworkDialog extends StatelessWidget {
  const ArtworkDialog(this.shell, this.dialog, {super.key});

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) => SkinnedDialog(
    shell: shell,
    dialog: dialog,
    title: (shell, text, width) => DialogManager.fitTitle(
      shell.requests.artwork?.title ?? text.artworkTitle,
      width,
    ),
    // Pressing the picture drags the window, as in the Album Art window.
    child: (shell, skin, close) => SkinDragTarget(
      cursor: skin.cursor(SkinCursor.titleBar),
      onStart: (_) => shell.dialogManager.startDrag(dialog),
      onUpdate: (_) => shell.dialogManager.updateDrag(dialog),
      child: ArtworkPage(
        image: shell.requests.artwork?.image,
        // WADLG_ITEMBG, like the Album Art window.
        background: skin.pledit.normalBg,
      ),
    ),
  );
}

class _SkinnedDialogFrame extends StatelessWidget {
  const _SkinnedDialogFrame({
    required this.shell,
    required this.dialog,
    required this.title,
    required this.child,
  });

  final AmpedShell shell;
  final AmpedDialog dialog;
  final SkinnedTitle title;
  final SkinnedChild child;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final skin = shell.skins.current.classicData;
    final size = shell.dialogManager.sizeOf(dialog);
    final scale = shell.player.uiScale;
    void close() => shell.dialogManager.close(dialog);
    final frame = SkinnedDialogFrame(
      skin: skin,
      title: title(shell, localizations, size.width),
      size: size,
      onClose: close,
      onDragStart: () => shell.dialogManager.startDrag(dialog),
      onDragUpdate: () => shell.dialogManager.updateDrag(dialog),
      onResizeStart: () => shell.dialogManager.startResize(dialog),
      onResizeUpdate: () => shell.dialogManager.updateResize(dialog),
      child: child(shell, skin, close),
    );
    // At the skin's pixel size, scaled up like the skinned windows.
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: size * scale,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          filterQuality: FilterQuality.none,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size.width,
            maxWidth: size.width,
            minHeight: size.height,
            maxHeight: size.height,
            child: frame,
          ),
        ),
      ),
    );
  }
}
