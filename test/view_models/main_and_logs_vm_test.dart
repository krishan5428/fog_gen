import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/repo/logs_service.dart';
import 'package:fog_gen_new/core/utils/application_class.dart';
import 'package:fog_gen_new/presentation/screens/logs/log_entry.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/main_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';

/// Local SR1 panel on 127.0.0.1 answering by request packet id.
class Sr1Panel {
  Sr1Panel._(this._s);
  final ServerSocket _s;
  final List<String> received = [];
  String connectReply =
      'S*000#1#004145098123236254#123456789123456#0#V0.1.1C#999999*E';
  final Map<String, String> replies = {
    '009': 'S*009#01*E',
    '008': 'S*008#0000*E',
    '007': 'S*007#01#10#00#11*E',
    '011': 'S*011#08301525112026*E',
    '020': 'S*020#3*E',
    '013': 'S*013#0*E',
  };

  static Future<Sr1Panel> start() async {
    final p = Sr1Panel._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    p._s.listen((c) {
      c.done.catchError((_) => c);
      c.listen((d) {
        final req = utf8.decode(d);
        p.received.add(req);
        final id = req.split('#')[2].replaceAll('*E', '');
        final r = id == '000' ? p.connectReply : p.replies[id];
        if (r != null) c.write(r);
      }, onError: (_) {});
    });
    return p;
  }

  int get port => _s.port;
  Iterable<String> get ids =>
      received.map((r) => r.split('#')[2].replaceAll('*E', ''));
  Future<void> close() => _s.close();
}

PanelData panelAt(int port) => PanelData.fromJson({
  'pnl_id': 1,
  'site_name': 'Site',
  'ip_add': '127.0.0.1',
  'port_no': '$port',
  'pass': '1234',
});

Future<void> until(bool Function() ok, {int seconds = 8}) async {
  for (var i = 0; i < seconds * 50 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

class FakeLogs extends Fake implements LogsService {
  FakeLogs(this.result);
  final Object result; // List or Exception

  @override
  Future<List<Map<String, dynamic>>> fetchLogs({
    required String pnlId,
    required String usrId,
    required String ipAdd,
    required String port,
    required String rcvrNo,
    required String accNo,
    required String lineNo,
    required String mac,
    required String ver,
  }) async {
    if (result is Exception) throw result;
    return result as List<Map<String, dynamic>>;
  }
}

void main() {
  group('MainNotifier (SR1 session)', () {
    late Sr1Panel panel;
    setUp(() async => panel = await Sr1Panel.start());
    tearDown(() => panel.close());

    test('connect: handshake stores MAC/version/id, loads the dashboard, '
        'then disconnect sends 013', () async {
      final p = panelAt(panel.port);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(mainProvider(p), (_, _) {});

      final notifier = container.read(mainProvider(p).notifier);
      await notifier.connect();

      var state = container.read(mainProvider(p));
      expect(state.isConnected, isTrue);
      expect(Application().macAddress, '004145098123236254');
      expect(Application().firmware, 'V0.1.1C');
      expect(Application().panelId, '999999');

      await until(() => !container.read(mainProvider(p)).isInitializing);
      state = container.read(mainProvider(p));
      expect(state.isInitializing, isFalse);
      expect(
        container
            .read(panelSR1Provider(state.activeSocketRepository!))
            .adminStatus,
        'ARMED',
      );

      await notifier.disconnect();
      state = container.read(mainProvider(p));
      expect(panel.ids, contains('013'));
      expect(state.isConnected, isFalse);
      expect(state.event, MainViewEvent.showDisconnectedToast);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test(
      'opening settings closes the link without a "Disconnected" toast',
      () async {
        final p = panelAt(panel.port);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.listen(mainProvider(p), (_, _) {});
        final notifier = container.read(mainProvider(p).notifier);
        await notifier.connect();
        await until(() => !container.read(mainProvider(p)).isInitializing);
        final seq = container.read(mainProvider(p)).eventSeq;

        await notifier.disconnect(notify: false);
        final state = container.read(mainProvider(p));
        expect(panel.ids, contains('013'), reason: 'panel is still told');
        expect(state.isConnected, isFalse);
        expect(state.event, isNot(MainViewEvent.showDisconnectedToast));
        expect(state.eventSeq, seq, reason: 'no new event at all');
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test('busy panel: kills the ghost session, retries once, then asks the '
        'user', () async {
      panel.connectReply = 'S*000#3#*E';
      final p = panelAt(panel.port);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(mainProvider(p), (_, _) {});

      final notifier = container.read(mainProvider(p).notifier);
      unawaited(notifier.connect());
      await until(
        () =>
            container.read(mainProvider(p)).event ==
            MainViewEvent.showAlreadyConnectedDialog,
        seconds: 10,
      );
      final state = container.read(mainProvider(p));
      expect(state.event, MainViewEvent.showAlreadyConnectedDialog);
      expect(panel.ids.where((i) => i == '000'), hasLength(2));
      expect(panel.ids, contains('013'));
      expect(state.isConnected, isFalse);
      expect(state.isConnecting, isFalse);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('unknown handshake reply → connection failed', () async {
      panel.connectReply = 'S*000#0#*E';
      final p = panelAt(panel.port);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(mainProvider(p), (_, _) {});

      await container.read(mainProvider(p).notifier).connect();
      final state = container.read(mainProvider(p));
      expect(state.isConnected, isFalse);
      expect(state.event, MainViewEvent.showConnectionFailedToast);
    });

    test('panel unreachable → connection failed', () async {
      final port = panel.port;
      await panel.close();
      final p = panelAt(port);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(mainProvider(p), (_, _) {});

      await container.read(mainProvider(p).notifier).connect();
      final state = container.read(mainProvider(p));
      expect(state.event, MainViewEvent.showConnectionFailedToast);
      expect(state.isConnecting, isFalse);
    });
  });

  group('LogsNotifier / LogEntry', () {
    final p = PanelData.fromJson({'pnl_id': 1});

    test('logs → success, parsed in order', () async {
      final container = ProviderContainer(
        overrides: [
          logsServiceProvider.overrideWithValue(
            FakeLogs([
              {'event_name': 'Fire', 'event_time': '25-11-2026 10:09:15'},
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(logsProvider(p), (_, _) {});

      await until(
        () => container.read(logsProvider(p)).status != LogsState.loading,
      );
      final state = container.read(logsProvider(p));
      expect(state.status, LogsState.success);
      expect(state.logs.single.message, 'Fire');
      expect(state.logs.single.timestamp, DateTime(2026, 11, 25, 10, 9, 15));
    });

    test('no logs → empty; service error → error', () async {
      final emptyContainer = ProviderContainer(
        overrides: [
          logsServiceProvider.overrideWithValue(
            FakeLogs(<Map<String, dynamic>>[]),
          ),
        ],
      );
      addTearDown(emptyContainer.dispose);
      emptyContainer.listen(logsProvider(p), (_, _) {});

      final errContainer = ProviderContainer(
        overrides: [
          logsServiceProvider.overrideWithValue(FakeLogs(Exception('x'))),
        ],
      );
      addTearDown(errContainer.dispose);
      errContainer.listen(logsProvider(p), (_, _) {});

      await until(
        () =>
            emptyContainer.read(logsProvider(p)).status != LogsState.loading &&
            errContainer.read(logsProvider(p)).status != LogsState.loading,
      );
      expect(emptyContainer.read(logsProvider(p)).status, LogsState.empty);
      expect(errContainer.read(logsProvider(p)).status, LogsState.error);
    });

    test('LogEntry round-trips; missing name → "Unknown Event"', () {
      final e = LogEntry.fromJson({'event_time': '01-02-2026 03:04:05'});
      expect(e.message, 'Unknown Event');
      expect(LogEntry.fromJson(e.toJson()).timestamp, e.timestamp);
    });
  });
}
