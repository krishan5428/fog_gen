import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// All app logging goes through AppLogger (hidden below warning level in
/// release builds), never print() / debugPrint().
void main() {
  test('no print() or debugPrint() in lib/ (use AppLogger)', () {
    final call = RegExp(r'(^|[^.\w])(debugPrint|print)\(');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (path == 'lib/core/logging/app_logger.dart') continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//') || line.startsWith('*')) continue;
        if (call.hasMatch(line)) offenders.add('$path:${i + 1}  $line');
      }
    }
    expect(offenders, isEmpty, reason: 'use AppLogger.d/i/w/e');
  });
}
