import 'dart:io';

import 'package:jaspr/server.dart';

import 'download_picker.dart';

class DownloadsSection extends AsyncStatelessComponent {
  const DownloadsSection({super.key});

  @override
  Future<Component> build(BuildContext context) async {
    final String? raw = await _readRelease();

    return DownloadPicker(releaseJson: raw);
  }

  Future<String?> _readRelease() async {
    for (final path in ['web/release.json', 'release.json', 'build/jaspr/release.json']) {
      final file = File(path);
      if (await file.exists()) return file.readAsString();
    }

    return null;
  }
}
