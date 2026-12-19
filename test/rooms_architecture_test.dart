import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rooms keep storage, domain rules and presentation independent', () {
    final root = Directory('lib/features/rooms');
    final directives = RegExp(
      r'''^(?:import|export) ['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final violations = <String>[];
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final parts = file.uri.pathSegments;
      final domain = parts.contains('domain');
      final data = parts.contains('data');
      final ui = parts.contains('presentation');
      for (final directive in directives.allMatches(file.readAsStringSync())) {
        final uri = directive[1]!;
        final target = file.uri.resolve(uri).pathSegments;
        final usesStorage =
            target.contains('data') ||
            uri.startsWith('package:cloud_firestore/') ||
            uri.startsWith('package:shared_preferences/');
        final usesUi = target.contains('presentation');
        final usesFlutter =
            uri.startsWith('package:flutter/') ||
            uri.startsWith('package:provider/') ||
            uri == 'dart:ui';
        if ((domain && (usesStorage || usesUi || usesFlutter)) ||
            (ui && usesStorage) ||
            (data && usesUi)) {
          violations.add('${file.path} imports $uri');
        }
      }
    }
    expect(violations, isEmpty);
  });
}
