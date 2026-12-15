import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/core/utils/application_class.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';

/// Answers SR1 reads by packet id ("S*1234#R#008*E" → replies['008']).
class FakeSr1 extends Fake implements SocketRepository {
  FakeSr1(this.replies);
  final Map<String, String> replies;
  final List<String> sent = [];

  @override
  Future<String> sendPacketSR1(String packet, {bool isPriority = false}) async {
    sent.add(packet);
    final id = packet.split('#')[2].replaceAll('*E', '');
    final r = replies[id];
    if (r == null) throw TimeoutException('Response Timeout');
    return r;
  }
}

Map<String, String> panel({
  String users = '01',
  String inputs = '0000',
  String outputs = '01#10#00#11',
  String time = '08301525112026', // 08:30:15 25-11-2026
  String signal = '3',
}) => {
  '009': 'S*009#$users*E',
  '008': 'S*008#$inputs*E',
  '007': 'S*007#$outputs*E',
  '011': 'S*011#$time*E',
  '020': 'S*020#$signal*E',
};

/// Mounts the notifier in a container and waits for its initial 5 reads.
Future<PanelSR1State> load(FakeSr1 repo) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.listen(panelSR1Provider(repo), (_, _) {});
  for (var i = 0; i < 100 && repo.sent.length < 5; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  await Future<void>.delayed(const Duration(milliseconds: 5));
  return container.read(panelSR1Provider(repo));
}

void main() {
  test('panel clock is 12-hour next to the AM / PM marker', () {
    expect(panelClockTime(DateTime(2026, 12, 15, 17, 51, 16)), '05:51:16');
    expect(panelClockTime(DateTime(2026, 12, 15, 0, 5, 9)), '12:05:09');
    expect(panelClockTime(DateTime(2026, 12, 15, 12, 0, 0)), '12:00:00');
    expect(panelClockTime(DateTime(2026, 12, 15, 8, 30, 15)), '08:30:15');
  });

  setUp(() => Application().mPassword = '1234');

  test('initial load reads 009, 008, 007, 011, 020 and parses them', () async {
    final repo = FakeSr1(panel());
    final state = await load(repo);

    expect(repo.sent.map((p) => p.split('#')[2].replaceAll('*E', '')), [
      '009',
      '008',
      '007',
      '011',
      '020',
    ]);
    expect(state.adminStatus, 'ARMED');
    expect(state.userStatus, 'DISARMED');
    expect(state.inputStatuses.take(4), [
      'NORMAL',
      'NORMAL',
      'NORMAL',
      'NORMAL',
    ]);
    expect(state.outputSounderStatus, 'ON');
    expect(state.outputAuto1Status, 'OFF');
    expect(state.outputAuto2Status, 'OFF');
    expect(state.outputAuto3Status, 'ON');
    expect(state.signalStrengthLevel, 3);
    expect(state.isPanelStatusLoading, isFalse);
    expect(state.isZoneStatusLoading, isFalse);
    expect(state.isConnectionHealthy, isTrue);
  });

  test('input statuses, system error and mains flags', () async {
    final state = await load(FakeSr1(panel(inputs: '134911')));
    expect(state.inputStatuses.take(4), [
      'ARM ALERT',
      'DISARM ALERT',
      'LONG OPEN',
      'DISABLE',
    ]);
    expect(state.isSystemErrorDetected, isTrue);
    expect(state.isMainsOk, isTrue);
  });

  test('mains code 9 in the 008 reply is still read as zones, not as '
      'user status (reply contains "009")', () async {
    final state = await load(FakeSr1(panel(users: '10', inputs: '000009')));
    expect(state.isMainsOk, isTrue, reason: '008 reply was not parsed');
    expect(state.inputStatuses.take(4), [
      'NORMAL',
      'NORMAL',
      'NORMAL',
      'NORMAL',
    ]);
    expect(
      state.adminStatus,
      'DISARMED',
      reason: '008 data overwrote 009 status',
    );
  });

  test('a panel time of 10:09 does not overwrite the arm status '
      '(011 reply contains "009")', () async {
    final state = await load(
      FakeSr1(panel(users: '11', time: '10091525112026')),
    );
    expect(state.adminStatus, 'DISARMED');
    expect(state.userStatus, 'DISARMED');
  });

  test(
    'signal level is clamped to 0..4; garbage replies are ignored',
    () async {
      final repo = FakeSr1(panel(signal: '9'));
      repo.replies['007'] = 'noise';
      final state = await load(repo);
      expect(state.signalStrengthLevel, 4);
      expect(state.outputSounderStatus, 'OFF'); // default, noise ignored
    },
  );

  test('panel not answering → connection unhealthy + failure event', () async {
    final repo = FakeSr1({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(panelSR1Provider(repo), (_, _) {});

    await Future<void>.delayed(const Duration(milliseconds: 20));
    final state = container.read(panelSR1Provider(repo));
    expect(state.isConnectionHealthy, isFalse);
    expect(state.event, PanelSR1ViewEvent.showCommandFailedToast);
    expect(state.isPanelStatusLoading, isFalse);
  });
}
