import 'dart:convert';

import 'package:amped_preset/amped_preset.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:markdown/markdown.dart' as markdown;

import '../repository.dart';

const String _specFolder = 'packages/amped_preset/doc';

/// The visualizer studio: a preset's code beside the preset running. This is
/// the page as it is served; `web/studio.dart` brings it to life.
class StudioPage extends StatelessComponent {
  const StudioPage({super.key});

  /// The presets that come with Amped, from the app's own files, as JSON
  /// that can sit inside a script element.
  static String presetsJson() => jsonEncode([
    for (final file in bundledPresets)
      () {
        final source = repositoryFile('assets/visualizers/$file.ampvis').replaceAll('\r\n', '\n');
        return {'file': file, 'name': Preset.parse(source).name, 'source': source};
      }(),
  ]).replaceAll('<', r'<');

  /// The language's reference, from the file the engine is documented in.
  static String referenceHtml() {
    final html = markdown.markdownToHtml(
      repositoryFile('$_specFolder/preset-language.md'),
      extensionSet: markdown.ExtensionSet.gitHubWeb,
    );
    // Links to other files of the repository go to them on GitHub.
    final base = Uri.parse('https://github.com/hanskokx/amped/tree/main/$_specFolder/');
    return withContents(html)
        .replaceAllMapped(
          RegExp('<a href="([^"#][^"]*)"'),
          (match) => '<a href="${base.resolve(match[1]!)}" target="_blank" rel="noopener"',
        )
        .replaceAllMapped(RegExp('<pre>(.*?)</pre>', dotAll: true), (match) => '<pre>${keepLines(match[1]!)}</pre>');
  }

  /// [html] with a table of contents before its first section, made from its
  /// headings so that the two always agree.
  static String withContents(String html) {
    final sections = <(String, List<String>)>[];
    for (final heading in RegExp('<h([23]) id="([^"]+)">(.*?)</h[23]>').allMatches(html)) {
      // A heading's own links would nest inside the entry's.
      final words = heading[3]!.replaceAll(RegExp('</?a[^>]*>'), '');
      final entry = '<a href="#${heading[2]}">$words</a>';
      if (heading[1] == '2' || sections.isEmpty) {
        sections.add((entry, []));
      } else {
        sections.last.$2.add(entry);
      }
    }
    final first = html.indexOf('<h2');
    if (first < 0) return html;
    // One line, as Jaspr indents the lines of raw HTML.
    final items = [
      for (final (entry, under) in sections)
        '<li>$entry${under.isEmpty ? '' : '<ul>${[for (final sub in under) '<li>$sub</li>'].join()}</ul>'}</li>',
    ].join();
    final contents = '<nav class="contents" aria-label="Contents"><h2>Contents</h2><ul>$items</ul></nav>';
    return html.replaceRange(first, first, contents);
  }

  @override
  Component build(BuildContext context) {
    final names = [
      for (final preset in jsonDecode(presetsJson()) as List<Object?>)
        if (preset case {'file': final String file, 'name': final String name}) (file, name),
    ];
    return Component.fragment([
      Document.head(
        title: 'Amped - Visualizer Studio',
        meta: {
          'description':
              'Write Amped visualizer presets in your browser, and watch them '
              'run as you type.',
        },
        children: [
          link(href: '/studio.css', rel: 'stylesheet'),
          script(src: '/studio.dart.js', defer: true),
        ],
      ),
      Component.element(
        tag: 'main',
        classes: 'studio',
        children: [
          _toolbar(names),
          _banner('studio-elsewhere', [
            span([
              _text(
                'This draft changed in another tab, so this one has stopped '
                'saving it.',
              ),
            ]),
            _button('studio-keep-mine', 'Keep this tab’s version'),
            _button('studio-take-theirs', 'Load the other one'),
          ]),
          _banner('studio-no-storage', [
            span([
              _text(
                'This browser isn’t keeping your work. Download it before you '
                'leave.',
              ),
            ]),
          ]),
          Component.element(
            tag: 'noscript',
            children: [
              p(classes: 'banner', [_text('The studio needs JavaScript.')]),
            ],
          ),
          div(classes: 'grid', [_editor(), _preview(), _panels()]),
          _replaceDialog(),
          _reference(),
          div(
            classes: 'drop-note',
            attributes: {'aria-hidden': 'true'},
            [
              _text('Drop a preset or an audio file'),
            ],
          ),
        ],
      ),
      Component.element(
        tag: 'script',
        id: 'studio-presets',
        attributes: {'type': 'application/json'},
        children: [RawText(presetsJson())],
      ),
    ]);
  }

  static Component _text(String words) => Component.text(words);

  static Component _element(
    String tag, {
    String? id,
    String? classes,
    Map<String, String>? attributes,
    List<Component> children = const [],
  }) => Component.element(tag: tag, id: id, classes: classes, attributes: attributes, children: children);

  static Component _button(String id, String label, {Map<String, String> attributes = const {}}) => _element(
    'button',
    id: id,
    attributes: {'type': 'button', ...attributes},
    children: [_text(label)],
  );

  static Component _banner(String id, List<Component> children) =>
      _element('div', id: id, classes: 'banner', attributes: {'hidden': '', 'role': 'alert'}, children: children);

  static Component _option(String value, String label, {String? id, Map<String, String> attributes = const {}}) =>
      _element('option', id: id, attributes: {'value': value, ...attributes}, children: [_text(label)]);

  static Component _hiddenFile(String id, String accept) =>
      _element('input', id: id, attributes: {'type': 'file', 'accept': accept, 'hidden': ''});

  static Component _toolbar(List<(String, String)> presets) => div(classes: 'toolbar', [
    div(classes: 'heading', [
      h1([_text('Visualizer Studio')]),
      p(classes: 'document', [
        span(id: 'studio-document', []),
        _element('span', id: 'studio-unsaved', attributes: {'hidden': ''}, children: [_text(' • not downloaded')]),
      ]),
    ]),
    div(classes: 'actions', [
      _element(
        'select',
        id: 'studio-load',
        attributes: {'aria-label': 'Load one of Amped’s presets'},
        children: [
          _option('', 'Load a built-in preset…'),
          for (final (file, name) in presets) _option(file, name),
        ],
      ),
      _button('studio-open', 'Open file…'),
      _button('studio-download', 'Download .ampvis'),
      _button('studio-format', 'Format', attributes: {'aria-keyshortcuts': 'Shift+Alt+F'}),
      _button('studio-reference-open', 'Language reference', attributes: {'aria-expanded': 'false'}),
      _hiddenFile('studio-file', Preset.extensions.map((e) => '.$e').join(',')),
    ]),
    _element('p', id: 'studio-notice', classes: 'notice', attributes: {'role': 'status'}),
  ]);

  static Component _editor() => section(classes: 'editor', [
    div(classes: 'code', [
      div(
        classes: 'numbers',
        attributes: {'aria-hidden': 'true'},
        [div(id: 'studio-numbers', [])],
      ),
      div(classes: 'text', [
        _element('pre', id: 'studio-colored', attributes: {'aria-hidden': 'true'}),
        _element(
          'textarea',
          id: 'studio-code',
          attributes: {
            'aria-label': 'Preset code',
            'aria-describedby': 'studio-tab-hint studio-status',
            'spellcheck': 'false',
            'autocomplete': 'off',
            'autocapitalize': 'off',
            'autocorrect': 'off',
            'wrap': 'off',
          },
        ),
      ]),
    ]),
    div(classes: 'status', [
      _element('p', id: 'studio-status', children: [_text('Loading…')]),
      _element(
        'p',
        id: 'studio-tab-hint',
        classes: 'hint',
        children: [_text('Tab indents. Press Esc, then Tab, to leave the editor.')],
      ),
    ]),
  ]);

  static Component _preview() => section(classes: 'preview', [
    _element(
      'div',
      id: 'studio-stage',
      classes: 'screen',
      children: [
        _element(
          'canvas',
          id: 'studio-canvas',
          attributes: {'role': 'img', 'aria-label': 'The preset running'},
        ),
        _element(
          'div',
          id: 'studio-error',
          classes: 'error',
          attributes: {'hidden': '', 'aria-live': 'polite'},
          children: [
            _element('h2', id: 'studio-error-heading'),
            _element('p', id: 'studio-error-where', classes: 'where'),
            _element('p', id: 'studio-error-message', classes: 'message'),
            _element('pre', id: 'studio-error-excerpt'),
            _element('p', id: 'studio-error-help', classes: 'help'),
            _element('p', id: 'studio-error-after', classes: 'hint'),
            _button('studio-go', 'Go to the line'),
            _button('studio-retry', 'Restart the preview'),
          ],
        ),
        _button('studio-exit', 'Exit fullscreen', attributes: {'hidden': ''}),
      ],
    ),
    _element(
      'p',
      id: 'studio-budget',
      classes: 'warning',
      attributes: {'hidden': ''},
      children: [
        _text(
          'The shapes reached the drawing limit, 8 times the picture’s '
          'pixels, so the rest of this frame was left out, as Amped would.',
        ),
      ],
    ),
    div(classes: 'transport', [
      _button('studio-restart', 'Restart'),
      _button('studio-pause', 'Pause', attributes: {'aria-pressed': 'false'}),
      _button('studio-fullscreen', 'Fullscreen'),
      label(classes: 'check', [
        _element('input', id: 'studio-full-size', attributes: {'type': 'checkbox'}),
        _text(' Full resolution'),
      ]),
      _element('span', id: 'studio-stats', classes: 'stats'),
    ]),
  ]);

  static Component _panels() => div(classes: 'panels', [
    section(classes: 'panel', [
      h2([_text('Sound')]),
      div(classes: 'row', [
        _element(
          'select',
          id: 'studio-source',
          attributes: {'aria-label': 'What the preview reacts to'},
          children: [
            _option('demo', 'Demo signal'),
            _option('file', 'Your file (choose one first)', id: 'studio-source-file', attributes: {'disabled': ''}),
            _option('microphone', 'Microphone', id: 'studio-source-microphone', attributes: {'hidden': ''}),
          ],
        ),
        _button('studio-audio-open', 'Choose audio file…'),
        _button('studio-microphone', 'Use microphone'),
        _hiddenFile('studio-audio-file', 'audio/*'),
      ]),
      div(classes: 'row', [
        _button('studio-sound', 'Turn sound on', attributes: {'aria-pressed': 'false'}),
        label(classes: 'volume', [
          _text('Volume '),
          _element(
            'input',
            id: 'studio-volume',
            attributes: {'type': 'range', 'min': '0', 'max': '100', 'value': '50'},
          ),
        ]),
      ]),
      _element('p', id: 'studio-sound-note', classes: 'hint', attributes: {'role': 'status'}),
      p(classes: 'hint', [
        _text('Your files and sound stay in your browser. Nothing is uploaded.'),
      ]),
    ]),
    section(classes: 'panel', [
      h2([_text('Settings')]),
      _element('div', id: 'studio-controls'),
      div(classes: 'control check', [
        _element('input', id: 'studio-title-switch', attributes: {'type': 'checkbox'}),
        label(attributes: {'for': 'studio-title-switch'}, [_text('Show song title')]),
      ]),
      div(classes: 'control', [
        label(attributes: {'for': 'studio-sample'}, [_text('Sample title')]),
        _element('input', id: 'studio-sample', attributes: {'type': 'text', 'maxlength': '200'}),
        _button('studio-replay', 'Show again'),
      ]),
      _button('studio-defaults', 'Reset to the preset’s defaults'),
    ]),
  ]);

  static Component _replaceDialog() => _element(
    'dialog',
    id: 'studio-replace',
    attributes: {'aria-labelledby': 'studio-replace-heading'},
    children: [
      _element(
        'form',
        attributes: {'method': 'dialog'},
        children: [
          h2(id: 'studio-replace-heading', [_text('Keep your changes?')]),
          p([
            span(id: 'studio-replace-name', []),
            _text(' has changes you haven’t downloaded. Opening '),
            span(id: 'studio-replace-next', []),
            _text(' replaces them.'),
          ]),
          div(classes: 'row', [
            _element('button', attributes: {'value': 'download'}, children: [_text('Download them, then open')]),
            _element('button', attributes: {'value': 'discard'}, children: [_text('Discard them and open')]),
            _element(
              'button',
              attributes: {'value': 'cancel', 'autofocus': ''},
              children: [_text('Cancel')],
            ),
          ]),
        ],
      ),
    ],
  );

  static Component _reference() => _element(
    'aside',
    id: 'studio-reference',
    attributes: {'hidden': '', 'aria-label': 'Language reference'},
    children: [
      _button('studio-reference-close', 'Close'),
      div(classes: 'reference-text', [RawText(referenceHtml())]),
    ],
  );
}
