import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Loads real fonts so golden baselines show legible text instead of the
/// test font's boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  const families = {
    'Roboto': [
      'Roboto-Regular.ttf',
      'Roboto-Italic.ttf',
      'Roboto-Medium.ttf',
      'Roboto-MediumItalic.ttf',
      'Roboto-Bold.ttf',
      'Roboto-BoldItalic.ttf',
    ],
    'monospace': ['JetBrainsMono-Regular.ttf', 'JetBrainsMono-Bold.ttf'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('test/goldens/fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  await testMain();
}
