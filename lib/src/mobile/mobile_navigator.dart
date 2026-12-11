import "package:amped_core/amped_core.dart";
import "package:material_ui/material_ui.dart";

/// The phone's [AppNavigator]: each destination is a page pushed on the
/// app's navigator. A destination is open once at a time; opening it again
/// leaves the page that is there.
class MobileNavigator implements AppNavigator {
  MobileNavigator({
    required this._navigator,
    required this._pages,
  });

  final NavigatorState? Function() _navigator;
  final Map<AppDestination, WidgetBuilder> _pages;
  final Map<AppDestination, Route<void>> _open = {};

  @override
  void open(AppDestination destination) {
    if (_open.containsKey(destination)) return;
    final builder = _pages[destination];
    final navigator = _navigator();
    if (builder == null || navigator == null) return;
    final route = MaterialPageRoute<void>(builder: builder);
    _open[destination] = route;
    navigator.push(route).whenComplete(() {
      if (_open[destination] == route) _open.remove(destination);
    });
  }

  @override
  void close(AppDestination destination) {
    final route = _open.remove(destination);
    if (route == null) return;
    if (route.isActive) _navigator()?.removeRoute(route);
  }

  @override
  bool isOpen(AppDestination destination) => _open.containsKey(destination);
}
