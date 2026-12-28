import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../commands/command_state.dart";
import "../commands/edit_target.dart";
import "../commands/studio_keys.dart";
import "../commands/studio_menus.dart";
import "../contracts/skin_studio_host.dart";
import "../controller/recent_skins.dart";
import "../generated/skin_studio_localizations.dart";

/// The studio's menus and keys around [child]: the bar in the window, or in the
/// system's menu bar where the host has one.
///
/// While a text field is typed in, Edit speaks for its text. While a dialog is
/// open, nothing but that is left.
class StudioMenuFrame extends StatefulWidget {
  const StudioMenuFrame({
    required this.host,
    required this.states,
    required this.child,
    required this.onOpenRecent,
    this.document = DocumentKind.none,
    super.key,
  });

  final SkinStudioHost host;
  final CommandStates Function() states;
  final DocumentKind document;
  final Widget child;

  /// Opens the skin at a path picked in File > Open recent, and says so when it
  /// cannot.
  final ValueChanged<String> onOpenRecent;

  @override
  State<StudioMenuFrame> createState() => _StudioMenuFrameState();
}

class _StudioMenuFrameState extends State<StudioMenuFrame> {
  final MenuStripController _menu = MenuStripController();
  late final EditTarget _target = EditTarget(menuOpen: () => _menu.isOpen);
  late final RecentSkins _recents = RecentSkins(widget.host.store);
  bool _current = true;

  CommandStates _states() =>
      _current ? {...widget.states(), ..._target.states} : _target.states;

  @override
  void initState() {
    super.initState();
    _target.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _target.dispose();
    if (widget.host.hasSystemMenus) widget.host.showMenus(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    _current = ModalRoute.of(context)?.isCurrent ?? true;
    final menus = studioMenus(
      l10n,
      _states(),
      document: widget.document,
      platform: defaultTargetPlatform,
      recent: [
        if (_current)
          for (final skin in _recents.all)
            (
              name: skin.path.split(RegExp(r"[/\\]")).last,
              open: () => widget.onOpenRecent(skin.path),
            ),
      ],
    );
    final system = widget.host.hasSystemMenus;
    if (system) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.host.showMenus(menus);
      });
    }
    return StudioKeys(
      states: _states,
      isFront: () => widget.host.isFront,
      menu: _menu,
      child: Column(
        children: [
          if (!system)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PlatformMenuStrip(
                menus: menus,
                moreLabel: l10n.skinStudioMenuMore,
                controller: _menu,
              ),
            ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}
