import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FogShield triggers a fogger, not an evacuation: no text the user can see
/// (string literals in lib/, the G4 alert names on the server) may say
/// "evacuate" / "evacuation". Comments and the MQTT protocol services copied
/// from FireNex (lib/features/mqtt/services/) are not user-facing.
void main() {
  final evac = RegExp('evacuat', caseSensitive: false);
  // A '…' or "…" literal on one line.
  final literal = RegExp(r'''(['"])((?:\\.|(?!\1).)*?)\1''');

  test('no "evacuation" text in the app', () {
    final hits = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.contains('features/mqtt/services/'));
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final code = lines[i].split('//').first;
        for (final m in literal.allMatches(code)) {
          if (evac.hasMatch(m.group(2)!)) hits.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(hits, isEmpty);
  });

  test('G4 alert for Output 1 is named "Trigger Fogger" on the server', () {
    final xml = File(
      'app_services/fogshield/4gcom_events.xml',
    ).readAsStringSync();
    expect(evac.hasMatch(xml), isFalse);
    expect(
      xml,
      contains(
        '<output code="1" notify="true" title="Trigger Fogger" '
        'body="Fogger triggered"/>',
      ),
    );
  });
}
