/// Small helpers over the browser's interfaces.
library;

import 'dart:js_interop';

import 'package:universal_web/web.dart' as web;

/// The element the page has with [id].
T byId<T extends web.Element>(String id) => web.document.getElementById(id)! as T;

web.HTMLElement element(String tag, {String? classes, String? text}) {
  final made = web.document.createElement(tag) as web.HTMLElement;
  if (classes != null) made.className = classes;
  if (text != null) made.textContent = text;
  return made;
}

void listen(web.EventTarget target, String type, void Function(web.Event event) handler) =>
    target.addEventListener(type, handler.toJS);

String escapeHtml(String text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
