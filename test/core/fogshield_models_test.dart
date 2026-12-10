import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/constants/fogshield_models.dart';
import 'package:fog_gen_new/core/api/api_client.dart';
import 'package:fog_gen_new/core/data/repo_impl/panel_repository_impl.dart';

/// Records the add_panel form fields and answers like the server.
class CaptureAdapter implements HttpClientAdapter {
  final Map<String, String> fields = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.data;
    if (data is FormData) {
      for (final f in data.fields) {
        fields[f.key] = f.value;
      }
    }
    return ResponseBody.fromString(
      jsonEncode({'status': true, 'msg': 'Added', 'pnl_id': 1}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<Map<String, String>> sendAdd(String panelName, String panelType) async {
  final adapter = CaptureAdapter();
  ApiClient.dio.httpClientAdapter = adapter;
  await PanelRepositoryImpl().addPanel(
    userId: '3',
    panelType: panelType,
    panelName: panelName,
    site: 'S',
    panelSimNumber: '',
    adminCode: '',
    adminMobileNumber: '',
    mobileNumberSubId: '',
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
    address: '',
    cOn: '',
    is_ip_gsm_panel: true,
    is_ip_panel: false,
    ip_address: '',
    port_no: '',
    static_ip_address: '',
    static_port_no: '',
    password: '',
    panel_acc_no: '',
    mac_id: '',
    version: '',
  );
  return adapter.fields;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('price list (Jan 2026)', () {
    test('12 panels: Pro ×8 and Nexus ×4, codes as in the price list', () {
      expect(FogShieldModels.of(FogShieldProduct.pro).map((m) => m.code), [
        'SEC FSG1A MG4I',
        'SEC FSG1B MG4I',
        'SEC FSG1E MG4I',
        'SEC FSG1H MG4I',
        'SEC FSG1A MG4',
        'SEC FSG1B MG4',
        'SEC FSG1E MG4',
        'SEC FSG1H MG4',
      ]);
      expect(FogShieldModels.of(FogShieldProduct.nexus).map((m) => m.code), [
        'SEC FSAG1A MG4I',
        'SEC FSAG1B MG4I',
        'SEC FSAG1A MG4',
        'SEC FSAG1B MG4',
      ]);
    });

    test('sizes match the price list', () {
      final size = {for (final m in FogShieldModels.all) m.code: m.cubicFeet};
      expect(size['SEC FSG1A MG4I'], 4590);
      expect(size['SEC FSG1B MG4'], 7000);
      expect(size['SEC FSG1E MG4I'], 17500);
      expect(size['SEC FSG1H MG4'], 28000);
      expect(size['SEC FSAG1B MG4I'], 7000);
    });

    test('MG4I = IP + GSM, MG4 = 4G (MQTT)', () {
      for (final m in FogShieldModels.all) {
        expect(m.hasIp, m.code.endsWith('MG4I'), reason: m.code);
        expect(m.variant, m.hasIp ? 'MG4I' : 'MG4');
      }
    });

    test('panel names are unique, plain ASCII, and found again', () {
      final names = FogShieldModels.all.map((m) => m.panelName).toList();
      expect(names.toSet().length, 12);
      expect(names.first, 'FogShield Pro 4590 cu ft (MG4I)');
      for (final m in FogShieldModels.all) {
        expect(m.panelName.codeUnits.every((c) => c < 128), isTrue);
        expect(FogShieldModels.byPanelName(m.panelName), same(m));
      }
    });

    test('older names are not price-list models', () {
      for (final old in [
        'FogShield Pro',
        'FogShield Nexus',
        'FogShield Edge',
        'FIRE PANEL-4 ZONE - F04L G4',
      ]) {
        expect(FogShieldModels.byPanelName(old), isNull, reason: old);
      }
    });
  });

  group('add_panel request', () {
    test('a price-list model sends its code as pnl_model', () async {
      final f = await sendAdd('FogShield Nexus 7000 cu ft (MG4)', '4GCOM');
      expect(f['pnl_model'], 'SEC FSAG1B MG4');
      expect(f['panel_name'], 'FogShield Nexus 7000 cu ft (MG4)');
    });

    test('delete: permanent=1 only when asked (failed G4 add)', () async {
      final adapter = CaptureAdapter();
      ApiClient.dio.httpClientAdapter = adapter;
      await PanelRepositoryImpl().deletePanel('1', 201, permanent: true);
      expect(adapter.fields['permanent'], '1');
      expect(adapter.fields['pnl_id'], '201');

      final plain = CaptureAdapter();
      ApiClient.dio.httpClientAdapter = plain;
      await PanelRepositoryImpl().deletePanel('1', 201);
      expect(plain.fields.containsKey('permanent'), isFalse);
    });

    test('an older name sends no pnl_model', () async {
      final f = await sendAdd('FogShield Pro', 'FOGGER PANEL');
      expect(f.containsKey('pnl_model'), isFalse);
    });
  });
}
