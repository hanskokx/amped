/// The behavior of a dropdown, whatever its looks: a button that opens a list
/// of buttons and takes it away again.
library;

import 'dart:js_interop';

import 'package:universal_web/web.dart' as web;

import 'dom.dart';

/// Opens and closes [menu] from [trigger], moves among its items with the
/// arrow keys, and closes it on Escape, on Tab, or on a press anywhere else.
/// What an item does is the caller's to wire, with [items].
class DropdownMenu {
  DropdownMenu(this.trigger, this.menu, {this.onOpen}) {
    listen(trigger, 'click', (_) => isOpen ? close() : open());
    listen(menu, 'keydown', _key);
    _outside = ((web.Event event) {
      // The page may have made new controls since: this one is then gone.
      if (!trigger.isConnected) {
        web.document.removeEventListener('pointerdown', _outside);
        return;
      }
      final target = event.target as web.Node?;
      if (target != null && !menu.contains(target) && !trigger.contains(target)) close();
    }).toJS;
    web.document.addEventListener('pointerdown', _outside);
  }

  final web.HTMLElement trigger;
  final web.HTMLElement menu;

  /// Called as the list opens, before it takes the focus.
  final void Function()? onOpen;

  late final JSFunction _outside;

  bool get isOpen => !menu.hasAttribute('hidden');

  /// The items that can be chosen now.
  List<web.HTMLElement> get items {
    final all = menu.querySelectorAll('button:not([hidden])');
    return [for (var i = 0; i < all.length; i++) all.item(i)! as web.HTMLElement];
  }

  void open() {
    if (isOpen) return;
    menu.hidden = false.toJS;
    trigger.setAttribute('aria-expanded', 'true');
    onOpen?.call();
    final chosen = menu.querySelector('[aria-checked="true"]') as web.HTMLElement?;
    (chosen ?? items.firstOrNull)?.focus();
  }

  void close({bool refocus = false}) {
    if (!isOpen) return;
    menu.hidden = true.toJS;
    trigger.setAttribute('aria-expanded', 'false');
    if (refocus) trigger.focus();
  }

  void _key(web.Event event) {
    final key = (event as web.KeyboardEvent).key;
    final all = items;
    final at = all.indexWhere((item) => item == web.document.activeElement);
    switch (key) {
      case 'Escape':
        event.preventDefault();
        close(refocus: true);
      case 'ArrowDown':
        event.preventDefault();
        all[(at + 1) % all.length].focus();
      case 'ArrowUp':
        event.preventDefault();
        all[(at - 1 + all.length) % all.length].focus();
      case 'Tab':
        close();
    }
  }
}
