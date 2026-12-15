// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/repo/panel_repo.dart';
import 'package:fog_gen_new/core/responses/add_panel_response.dart';
import 'package:fog_gen_new/core/responses/delete_panel_response.dart';
import 'package:fog_gen_new/core/responses/panel_response.dart';
import 'package:fog_gen_new/core/responses/update_panel_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

PanelData panel(int id, {String site = 'S'}) =>
    PanelData.fromJson({'pnl_id': id, 'usr_id': '3', 'site_name': site});

/// Server double with an on/off "network".
class FakeServer extends Fake implements PanelRepo {
  bool online = true;
  List<PanelData> panels = [panel(1, site: 'One')];
  final List<String> calls = [];
  UpdatePanelResponse? updateReply;
  bool serverUpdatedNoData = false;

  /// Reachable, but answers with something that isn't JSON (PHP error).
  bool brokenReply = false;

  void _net() {
    if (!online) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
  }

  @override
  Future<PanelResponse> getPanels(String userId) async {
    calls.add('get');
    _net();
    return PanelResponse(status: true, panelsData: panels, msg: '');
  }

  @override
  Future<AddPanelResponse> addPanel({
    required String userId,
    required String panelType,
    required String panelName,
    required String site,
    required String panelSimNumber,
    required String adminCode,
    required String adminMobileNumber,
    required String mobileNumberSubId,
    required String mobileNumber1,
    required String mobileNumber2,
    required String mobileNumber3,
    required String mobileNumber4,
    required String mobileNumber5,
    required String mobileNumber6,
    required String mobileNumber7,
    required String mobileNumber8,
    required String mobileNumber9,
    required String mobileNumber10,
    required String address,
    required String cOn,
    required String ip_address,
    required String port_no,
    required String static_ip_address,
    required String static_port_no,
    required String password,
    required bool is_ip_panel,
    required bool is_ip_gsm_panel,
    required String panel_acc_no,
    required String mac_id,
    required String version,
    String imei = '',
  }) async {
    calls.add('add $site');
    _net();
    panels = [...panels, panel(panels.length + 1, site: site)];
    return AddPanelResponse(status: true, msg: 'Added');
  }

  @override
  Future<DeletePanelResponse> deletePanel(
    String userId,
    int panelId, {
    bool permanent = false,
  }) async {
    calls.add('delete $panelId');
    _net();
    panels = panels.where((p) => p.pnlId != panelId).toList();
    return DeletePanelResponse(status: true, msg: 'ok');
  }

  @override
  Future<UpdatePanelResponse> updatePanelData(
    String userId,
    int panelId,
    String key,
    String value,
  ) async {
    calls.add('update $panelId $key=$value');
    _net();
    if (serverUpdatedNoData) {
      throw const FormatException('SERVER_UPDATED_BUT_NO_DATA');
    }
    if (brokenReply) {
      throw const FormatException('Unexpected updatePanelData response format');
    }
    return updateReply ??
        UpdatePanelResponse(status: true, msg: 'ok', panelData: panel(panelId));
  }
}

Future<void> addFog(PanelsNotifier n, String site) => n.addPanel(
  userId: '3',
  panelType: 'FOGGER PANEL',
  panelName: 'FogShield Pro',
  site: site,
  panelSimNumber: '9876543210',
  adminCode: '1234',
  adminMobileNumber: '9999999999',
  mobileNumberSubId: '0',
  mobileNumber1: '',
  mobileNumber2: '',
  mobileNumber3: '',
  mobileNumber4: '',
  mobileNumber5: '',
  mobileNumber6: '',
  mobileNumber7: '',
  mobileNumber8: '',
  mobileNumber9: '',
  mobileNumber10: '',
  address: 'A',
  cOn: '',
  is_ip_gsm_panel: false,
  is_ip_panel: true,
  ip_address: '1.2.3.4',
  port_no: '5000',
  static_ip_address: '',
  static_port_no: '',
  password: '1234',
  panel_acc_no: '999999',
  mac_id: 'mac',
  version: 'V1',
);

/// Waits until the server has seen [n] list fetches (the notifier's own
/// refresh after an add/delete has then finished its sync attempt).
Future<void> fetches(FakeServer s, int n) async {
  for (var i = 0; i < 300 && s.calls.where((c) => c == 'get').length < n; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  await Future<void>.delayed(const Duration(milliseconds: 10));
}

Future<List<dynamic>> pending(String key) async {
  final s = (await SharedPreferences.getInstance()).getString(key);
  return s == null || s.isEmpty ? [] : json.decode(s) as List;
}

void main() {
  late FakeServer server;
  late ProviderContainer container;
  late StreamController<PanelsState> statesCtrl;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeServer();
    statesCtrl = StreamController<PanelsState>.broadcast();
    container = ProviderContainer(
      overrides: [panelRepoProvider.overrideWithValue(server)],
    );
    container.listen<PanelsState>(
      panelsProvider,
      (_, next) => statesCtrl.add(next),
      fireImmediately: false,
    );
  });

  tearDown(() async {
    container.dispose();
    await statesCtrl.close();
  });

  Future<PanelsState> nextEvent(PanelEvent event) => statesCtrl.stream
      .firstWhere((s) => s.event == event)
      .timeout(const Duration(seconds: 3));

  Future<void> shows(List<String> sites) => statesCtrl.stream
      .firstWhere(
        (s) =>
            s.event == PanelEvent.loadSuccess &&
            s.panels.map((p) => p.siteName).toList().toString() ==
                sites.toString(),
      )
      .timeout(const Duration(seconds: 3));

  PanelsNotifier notifier() => container.read(panelsProvider.notifier);

  test('getPanels online: shows server list and caches it', () async {
    final f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
    final cached = (await SharedPreferences.getInstance()).getString(
      PanelsNotifier.CACHED_PANELS_KEY,
    );
    expect(cached, contains('One'));
  });

  test('getPanels offline: shows the cached list', () async {
    var f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
    server.online = false;
    server.panels = [];
    f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
  });

  test(
    'add offline → "Saved Offline.", queued, sent on next online refresh',
    () async {
      server.online = false;
      final ok = nextEvent(PanelEvent.addSuccess);
      unawaited(addFog(notifier(), 'Off'));
      expect((await ok).eventMessage, 'Saved Offline.');
      await fetches(server, 1);
      expect(await pending(PanelsNotifier.PENDING_ADDS_KEY), hasLength(1));

      server.online = true;
      final f = shows(['One', 'Off']);
      await notifier().getPanels(userId: '3');
      await f;
      // 1 offline add + 1 failed offline sync + 1 successful sync.
      expect(server.calls.where((c) => c == 'add Off'), hasLength(3));
      expect(server.panels.where((p) => p.siteName == 'Off'), hasLength(1));
      expect(await pending(PanelsNotifier.PENDING_ADDS_KEY), isEmpty);
    },
  );

  test(
    'delete offline → removed from cache, queued, sent when online',
    () async {
      final f = shows(['One']);
      await notifier().getPanels(userId: '3');
      await f;

      server.online = false;
      final ok = nextEvent(PanelEvent.deleteSuccess);
      unawaited(notifier().deletePanel(userId: '3', panelId: 1));
      expect((await ok).eventMessage, 'Deleted Offline');
      await fetches(server, 2);
      expect(await pending(PanelsNotifier.PENDING_DELETES_KEY), [
        {'id': 1},
      ]);

      server.online = true;
      await notifier().getPanels(userId: '3');
      await fetches(server, 3);
      expect(server.panels, isEmpty);
      expect(await pending(PanelsNotifier.PENDING_DELETES_KEY), isEmpty);
    },
  );

  test(
    'update offline → local cache changed, queued, sent when online',
    () async {
      final f = shows(['One']);
      await notifier().getPanels(userId: '3');
      await f;

      server.online = false;
      final ok = nextEvent(PanelEvent.updateSuccess);
      unawaited(
        notifier().updatePanelData(
          userId: '3',
          panelId: 1,
          key: 'site_name',
          value: 'Renamed',
        ),
      );
      final s = await ok;
      expect(s.eventMessage, 'Updated Offline');
      expect(s.updatedPanel?.siteName, 'Renamed');
      expect(await pending(PanelsNotifier.PENDING_UPDATES_KEY), hasLength(1));

      server.online = true;
      final synced = nextEvent(PanelEvent.loadSuccess);
      await notifier().getPanels(userId: '3');
      await synced;
      await Future<void>.delayed(Duration.zero);
      expect(server.calls, contains('update 1 site_name=Renamed'));
      expect(await pending(PanelsNotifier.PENDING_UPDATES_KEY), isEmpty);
    },
  );

  test('server saved but returned no data → success, not queued', () async {
    final f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
    server.serverUpdatedNoData = true;
    final ok = nextEvent(PanelEvent.updateSuccess);
    unawaited(
      notifier().updatePanelData(
        userId: '3',
        panelId: 1,
        key: 'site_name',
        value: 'X',
      ),
    );
    expect((await ok).eventMessage, 'Updated Successfully');
    expect(await pending(PanelsNotifier.PENDING_UPDATES_KEY), isEmpty);
  });

  test('server rejects an update → failure, not queued offline', () async {
    server.updateReply = UpdatePanelResponse(status: false, msg: 'Denied');
    final bad = nextEvent(PanelEvent.updateFailure);
    unawaited(
      notifier().updatePanelData(
        userId: '3',
        panelId: 1,
        key: 'site_name',
        value: 'X',
      ),
    );
    expect((await bad).eventMessage, 'Denied');
    expect(await pending(PanelsNotifier.PENDING_UPDATES_KEY), isEmpty);
  });

  test('broken server reply → "Update failed", not "Updated Offline", '
      'nothing queued, cache unchanged', () async {
    final f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
    server.brokenReply = true;
    final bad = nextEvent(PanelEvent.updateFailure);
    unawaited(
      notifier().updatePanelData(
        userId: '3',
        panelId: 1,
        key: 'site_name',
        value: 'X',
      ),
    );
    expect((await bad).eventMessage, 'Update failed. Please try again.');
    expect(await pending(PanelsNotifier.PENDING_UPDATES_KEY), isEmpty);
    expect(notifier().state.panels.single.siteName, 'One');
  });

  test('two refreshes at once send a queued offline add only once', () async {
    server.online = false;
    final ok = nextEvent(PanelEvent.addSuccess);
    unawaited(addFog(notifier(), 'Off'));
    await ok;
    await fetches(server, 1);

    server.online = true;
    // e.g. the list screen refreshing while a pull-to-refresh runs.
    unawaited(notifier().getPanels(userId: '3'));
    unawaited(notifier().getPanels(userId: '3'));
    await fetches(server, 3);

    expect(
      server.panels.where((p) => p.siteName == 'Off'),
      hasLength(1),
      reason: 'the queued panel was added to the server twice',
    );
    expect(await pending(PanelsNotifier.PENDING_ADDS_KEY), isEmpty);
  });

  test('reset forgets the list held in memory (logout)', () async {
    final f = shows(['One']);
    await notifier().getPanels(userId: '3');
    await f;
    notifier().reset();
    final state = container.read(panelsProvider);
    expect(state.panels, isEmpty);
    expect(state.event, PanelEvent.none);
  });
}
