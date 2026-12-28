import "package:amped_website/common/components/platform_info_provider.dart";
import "package:amped_website/common/download/release.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/home/hero/downloads/download_platform_selector.dart";
import "package:amped_website/home/hero/downloads/selectable_os.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

@client
class OsSelector extends StatefulComponent {
  const OsSelector({this.release, super.key});

  final Release? release;

  @override
  State<OsSelector> createState() => _OsSelectorState();
}

class _OsSelectorState extends State<OsSelector> {
  Os? _selectedOs;
  bool _didAutoSelect = false;

  void _syncInitialOs(BuildContext context) {
    if (_didAutoSelect) return;

    final Os? scopeOs = DownloadPlatformScope.maybeOf(context);
    if (scopeOs != null && scopeOs != Os.unknown) {
      _selectedOs = scopeOs;
      _didAutoSelect = true;
      return;
    }

    final Os? detectedOs = PlatformScope.maybeOf(context)?.os;
    if (detectedOs != null && detectedOs != Os.unknown) {
      _selectedOs = detectedOs;
      _didAutoSelect = true;
      DownloadPlatformScope.set(context, detectedOs);
    }
  }

  /// macOS, Windows and Linux, then the rest by name.
  String _sortKey(Os os) => switch (os) {
    Os.macos => " 0",
    Os.windows => " 1",
    Os.linux => " 2",
    _ => os.platform,
  };

  @override
  Component build(BuildContext context) {
    _syncInitialOs(context);

    final Os activeOs = DownloadPlatformScope.maybeOf(context) ?? _selectedOs ?? Os.unknown;
    final Os? detectedOs = PlatformScope.maybeOf(context)?.os;

    final List<Os> availableOs = [...?component.release?.availableOs]
      ..sort((Os a, Os b) {
        // LuneOS / Lunacy is last, out of alphabetical order.
        if (a == Os.webos) return 1;
        if (b == Os.webos) return -1;
        if (detectedOs != null && detectedOs != Os.unknown) {
          if (a == detectedOs) return -1;
          if (b == detectedOs) return 1;
        }
        return _sortKey(a).compareTo(_sortKey(b));
      });

    return div([
      for (final Os os in availableOs)
        SelectableOs(
          os,
          isSelected: activeOs == os,
          onSelect: () {
            setState(() {
              _didAutoSelect = true;
              _selectedOs = os;
            });
            DownloadPlatformScope.set(context, os);
          },
        ),
    ]);
  }
}
