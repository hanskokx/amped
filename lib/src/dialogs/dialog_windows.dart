import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skins/amped_skins.dart";
import "package:material_ui/material_ui.dart";

import "../app/amped_shell.dart";
import "../app/dialog_manager.dart";
import "../app/library_content.dart";
import "../common/amped_dialog.dart";
import "../main_window/presets_window.dart";
import "artwork_page.dart";
import "dialog_theme.dart";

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
    return ListenableBuilder(
      listenable: Listenable.merge([
        shell,
        ?shell.skin.wasabi?.colorThemes,
      ]),
      builder: (context, _) => _app(
        localizations,
        skinThemeOf(shell),
        body,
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

  Widget _app(AppLocalizations localizations, ThemeData theme, Widget body) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(localizations.localeName),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: theme,
      home: Scaffold(
        backgroundColor: dialog.skinned ? const Color(0x00000000) : null,
        body: body,
      ),
    );
  }
}

/// A skinned dialog in the skin's frame (`gen.bmp`), with the skin's colours,
/// without the OS title bar.
class SkinnedDialog extends StatelessWidget {
  const SkinnedDialog({required this.shell, required this.dialog, super.key});

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) => _SkinnedDialogFrame(
        shell: shell,
        dialog: dialog,
      ),
    );
  }
}

class _SkinnedDialogFrame extends StatelessWidget {
  const _SkinnedDialogFrame({required this.shell, required this.dialog});

  final AmpedShell shell;
  final AmpedDialog dialog;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final skin = shell.skins.current.classicData;
    final size = shell.dialogManager.sizeOf(dialog);
    final scale = shell.player.uiScale;
    void close() => shell.dialogManager.close(dialog);
    final autoLoad = shell.presetsAutoLoad;
    final frame = SkinnedDialogFrame(
      skin: skin,
      title: switch (dialog) {
        AmpedDialog.searchPlaylist => localizations.jumpToFileTitle,
        AmpedDialog.artwork => DialogManager.fitTitle(
          shell.requests.artwork?.title ?? localizations.artworkTitle,
          size.width,
        ),
        _ =>
          autoLoad
              ? localizations.ampedAutoLoadPresetsTitle
              : localizations.ampedPresetsTitle,
      },
      size: size,
      onClose: close,
      onDragStart: () => shell.dialogManager.startDrag(dialog),
      onDragUpdate: () => shell.dialogManager.updateDrag(dialog),
      onResizeStart: () => shell.dialogManager.startResize(dialog),
      onResizeUpdate: () => shell.dialogManager.updateResize(dialog),
      child: switch (dialog) {
        // Pressing the picture drags the window, as in the Album Art
        // window.
        AmpedDialog.artwork => SkinDragTarget(
          cursor: skin.cursor(SkinCursor.titleBar),
          onStart: (_) => shell.dialogManager.startDrag(dialog),
          onUpdate: (_) => shell.dialogManager.updateDrag(dialog),
          child: ArtworkPage(
            image: shell.requests.artwork?.image,
            // WADLG_ITEMBG, like the Album Art window.
            background: skin.pledit.normalBg,
          ),
        ),
        AmpedDialog.searchPlaylist => PlaylistSearchPage(
          playlist: shell.player.playlist,
          skin: skin,
          onPlay: (index) => unawaited(shell.player.playIndex(index)),
          onClose: close,
        ),
        _ => PresetsWindow(
          key: ValueKey(autoLoad),
          mode: shell.presetsMode,
          skin: skin,
          autoLoad: autoLoad,
          player: shell.player,
          onClose: close,
        ),
      },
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
