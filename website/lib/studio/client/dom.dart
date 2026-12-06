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

/// Writes [words] as the label of the button [button], which may have an icon
/// before it.
void setLabel(web.Element button, String words) => (button.querySelector('span') ?? button).textContent = words;

void listen(web.EventTarget target, String type, void Function(web.Event event) handler) =>
    target.addEventListener(type, handler.toJS);

String escapeHtml(String text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

/// Tells a slider's stylesheet how far along the track the thumb is, so the
/// track can be filled up to it.
void showFill(web.HTMLInputElement slider) {
  final min = double.tryParse(slider.min) ?? 0;
  final max = double.tryParse(slider.max) ?? 100;
  final at = max > min ? ((double.tryParse(slider.value) ?? min) - min) / (max - min) : 0;
  slider.style.setProperty('--fill', '${(at * 100).toStringAsFixed(2)}%');
}
