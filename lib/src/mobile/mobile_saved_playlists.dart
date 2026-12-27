import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:material_ui/material_ui.dart";

import "../player/player_state.dart";
import "mobile_files.dart";

/// The handheld app's saved playlists: saving the playlist under a name,
/// loading one back, renaming and importing a list file.
class MobileSavedPlaylists {
  MobileSavedPlaylists({
    required this.player,
    required this.playlists,
    required this.localizations,
    required this._showMessage,
    required this._context,
    required this._supportFolder,
    required this._goHome,
    required this.showPlaylists,
  });

  final PlayerState player;
  final SavedPlaylists playlists;
  final AppLocalizations localizations;
  final void Function(String message) _showMessage;
  final BuildContext? Function() _context;

  /// The app's own folder, where its files are.
  final Future<String> Function() _supportFolder;

  /// Back to the player, off the pages above it.
  final VoidCallback _goHome;

  /// Opens the page of the saved playlists, to load one.
  final VoidCallback showPlaylists;

  /// Asks for a name, offering [value]; null when cancelled, or when left
  /// empty unless [allowEmpty].
  Future<String?> askName(
    String title,
    String value, {
    bool allowEmpty = false,
  }) => _promptName(title, value, allowEmpty: allowEmpty);

  /// Saves the playlist under a name that is asked for, in place of any
  /// saved under it before.
  Future<void> saveList() async {
    if (player.playlist.isEmpty) {
      _showMessage(localizations.mobileSaveQueueEmpty);
      return;
    }
    final name = await _promptName(
      localizations.mlPlaylistNamePrompt,
      localizations.mlPlaylistDefaultName,
    );
    if (name != null) await saveAs(name);
  }

  /// Saves the playlist as [name].
  Future<void> saveAs(String name) async {
    final replaced = [
      for (final saved in playlists.playlists)
        if (saved.name == name) saved.id,
    ];
    await playlists.create(name, [
      for (final entry in player.playlist.entries)
        SavedPlaylistItem(
          entry.location,
          title: entry.title,
          duration: entry.duration,
        ),
    ]);
    for (final id in replaced) {
      await playlists.delete(id);
    }
    _showMessage(localizations.mobilePlaylistSaved(name));
  }

  /// Keeps [items] as a new saved playlist, offering [name] for it.
  Future<void> copy(String name, List<SavedPlaylistItem> items) async {
    final picked = await _promptName(localizations.mlPlaylistNamePrompt, name);
    if (picked == null) return;
    await playlists.create(picked, items);
    _showMessage(localizations.mobilePlaylistSaved(picked));
  }

  /// Adds the tracks of the player's playlist to the saved playlist [id].
  Future<void> addQueueTo(int id) async {
    if (player.playlist.isEmpty) {
      _showMessage(localizations.mobileAddQueueEmpty);
      return;
    }
    await playlists.appendItems(id, [
      for (final entry in player.playlist.entries)
        SavedPlaylistItem(
          entry.location,
          title: entry.title,
          duration: entry.duration,
        ),
    ]);
  }

  /// Puts [saved] in place of the playlist and goes back to the player.
  Future<void> load(SavedPlaylist saved) async {
    _goHome();
    final support = await _supportFolder();
    // Through a list file, which keeps the titles it was saved with.
    final folder = await Directory(support).createTemp("amped-list");
    try {
      final path = "${folder.path}/list.m3u8";
      await playlists.export(
        SavedPlaylist(saved.id, saved.name, [
          for (final item in saved.items)
            SavedPlaylistItem(
              relocatedLocation(item.location, support),
              title: item.title,
              duration: item.duration,
            ),
        ]),
        path,
      );
      player.stop();
      if (saved.items.isEmpty) {
        player.playlist.clear();
      } else {
        await player.playlist.replace([path], trustListTitles: false);
      }
    } finally {
      await folder.delete(recursive: true);
    }
  }

  Future<void> rename(SavedPlaylist saved) async {
    final name = await _promptName(
      localizations.mlRenamePlaylistTitle,
      saved.name,
    );
    if (name != null) await playlists.rename(saved.id, name);
  }

  /// Keeps the playlist file at [path], called [fileName], as a saved
  /// playlist and loads it (unless [load] is false). Of its entries, those
  /// that can be reached from here are kept: addresses, and files the app can
  /// read. Returns whether there were any.
  Future<bool> import(
    String path,
    String fileName, {
    bool load = true,
  }) async {
    final listed = await Playlist.readList(path);
    final items = [
      for (final item in listed)
        if (item.location.contains("://") || File(item.location).existsSync())
          SavedPlaylistItem(
            item.location,
            title: item.title,
            duration: item.duration,
          ),
    ];
    if (items.isEmpty) {
      _showMessage(localizations.mobileNothingInPlaylist);
      return false;
    }
    final dot = fileName.lastIndexOf(".");
    final saved = await playlists.create(
      dot > 0 ? fileName.substring(0, dot) : fileName,
      items,
    );
    if (load) await this.load(saved);
    if (items.length < listed.length) {
      _showMessage(
        localizations.mobileSkippedEntries(listed.length - items.length),
      );
    }
    return true;
  }

  Future<String?> _promptName(
    String title,
    String value, {
    bool allowEmpty = false,
  }) async {
    final context = _context();
    if (context == null) return null;
    final name = await showPlatformDialog<String>(
      context: context,
      builder: (_) =>
          _NameDialog(title: title, value: value, text: localizations),
    );
    final trimmed = name?.trim();
    if (trimmed == null || (trimmed.isEmpty && !allowEmpty)) return null;
    return trimmed;
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.value,
    required this.text,
  });

  final String title;
  final String value;
  final AppLocalizations text;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.value,
  );

  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_pickOut);
  }

  /// After the frame: taking the focus puts the cursor at the end.
  void _pickOut() {
    if (!_focus.hasFocus) return;
    _focus.removeListener(_pickOut);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _name.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _name.text.length,
      );
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PlatformDialog(
    title: Text(widget.title),
    content: PlatformTextField(
      controller: _name,
      focusNode: _focus,
      autofocus: true,
      onSubmitted: (name) => Navigator.of(context).pop(name),
    ),
    actions: [
      PlatformTextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.text.cancel),
      ),
      PlatformTextButton(
        onPressed: () => Navigator.of(context).pop(_name.text),
        child: Text(widget.text.ok),
      ),
    ],
  );
}
