import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UI-4.2: CustomNavigation is gone. Top-level places use go_router
/// (`context.go(AppRoutes...)`); other pages use `Navigator` directly.
void main() {
  test('no CustomNavigation in lib/', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('CustomNavigation') ||
            lines[i].contains('utils/navigation.dart')) {
          offenders.add('$path:${i + 1}  ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'use go_router or Navigator');
  });
}
