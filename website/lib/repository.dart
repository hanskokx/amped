/// Files of the repository the site is built from. They are read while the
/// pages are generated, so that the site never holds copies of its own.
library;

import 'dart:io';

/// [html], the inside of a `pre`, with its line ends written as entities.
/// Jaspr indents the lines of raw HTML, which a `pre` would show.
String keepLines(String html) => html.replaceAll('\n', '&#10;');

/// The text of the file at [path] from the repository's root. The site is
/// built in `website/`.
String repositoryFile(String path) {
  for (final root in const ['..', '.']) {
    final file = File('$root/$path');
    if (file.existsSync()) return file.readAsStringSync();
  }
  throw StateError('$path was not found. Build the site from the website folder.');
}
