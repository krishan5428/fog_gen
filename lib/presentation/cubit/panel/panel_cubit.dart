import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:fog_gen_new/constants/strings.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/features/mqtt/repository/fourg_repository.dart';
import 'package:fog_gen_new/core/repo/panel_repo.dart';
import 'package:fog_gen_new/core/responses/add_panel_response.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

part 'panel_state.dart';

class PanelCubit extends Cubit<PanelState> {
  final PanelRepo panelRepo;
  // Only needed for G4 (4GCOM) provisioning. See docs/G4_MQTT_FLOW.md.
  final FourGRepository? fourGRepository;

  /// Wait after each G4 provisioning write before reading it back.
  @visibleForTesting
  Duration fourGWriteSettle = const Duration(seconds: 3);

  /// G4 read-backs after a write: some devices apply the write a few seconds
  /// late (seen 30 Nov 2026), so read up to this many times, [fourGWriteSettle]
  /// apart, before calling the write failed.
  int fourGReadAttempts = 3;

  Future<String?> _readBack(
    Future<String?> Function() read,
    bool Function(String? reply) ok,
  ) async {
    String? reply;
    for (var i = 0; i < fourGReadAttempts; i++) {
      await Future.delayed(fourGWriteSettle);
      reply = await read();
      if (ok(reply)) return reply;
      AppLogger.d("⏳ Read-back ${i + 1}/$fourGReadAttempts not yet: $reply");
    }
    return reply;
  }

  static const String CACHED_PANELS_KEY = 'cached_panel_list';
  static const String PENDING_ADDS_KEY = 'pending_panels_list';
  static const String PENDING_UPDATES_KEY = 'pending_updates_list';
  static const String PENDING_DELETES_KEY = 'pending_deletes_list';

  PanelCubit(this.panelRepo, [this.fourGRepository]) : super(PanelInitial());

  /// Forgets the panel list held in memory. PanelCubit lives for the whole
  /// app, so call this on logout; otherwise the next user briefly sees the
  /// previous user's panels.
  void resetState() => emit(PanelInitial());

  // ... [getPanel, _emitCachedData, _loadFromCacheFallback omitted for brevity, keep them as they were] ...
  // Please ensure you keep the getPanel() methods and others as they were in your original file.
  // I am including them below fully for completeness.

  void getPanel({required String userId}) async {
    bool hasCachedData = await _emitCachedData();

    if (!hasCachedData) {
      emit(PanelLoading());
    }

    try {
      await _syncPendingOnce(userId);
      final response = await panelRepo.getPanels(userId);

      if (response.status) {
        await _cachePanels(response.panelsData);
        await _emitCachedData(fromServer: true);
      } else {
        if (!hasCachedData) _loadFromCacheFallback();
      }
    } catch (e) {
      if (!hasCachedData) _loadFromCacheFallback();
    }
  }

  Future<bool> _emitCachedData({bool fromServer = false}) async {
    try {
      final cachedString = await SharedPreferenceHelper.getString(
        CACHED_PANELS_KEY,
      );
      List<PanelData> cachedList = [];
      if (cachedString != null && cachedString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(cachedString);
        cachedList = jsonList.map((e) => PanelData.fromJson(e)).toList();
      }

      final pendingAdds = await _getPendingList(PENDING_ADDS_KEY);
      final combined = [...pendingAdds, ...cachedList];
      emit(GetPanelsSuccess(panelsData: combined, fromServer: fromServer));
      return true;
    } catch (e) {
      if (kDebugMode) {
        AppLogger.w("Cache load error: $e");
      }
    }
    return false;
  }

  void _loadFromCacheFallback() async {
    final success = await _emitCachedData();
    if (!success) {
      emit(GetPanelsFailure(message: 'No internet and no data available.'));
    }
  }

  // ===========================================================================
  // 2. BATCH UPDATE
  // ===========================================================================
  void updatePanelDataList({
    required String userId,
    required int panelId,
    required List<String> keys,
    required List<dynamic> values,
  }) async {
    emit(PanelLoading());
    try {
      final response = await panelRepo.updatePanelDataInList(
        userId,
        panelId,
        keys,
        values,
      );
      if (response.status && response.panelData != null) {
        emit(
          UpdatePanelsSuccess(
            msg: response.msg,
            panelData: response.panelData!,
          ),
        );
        getPanel(userId: userId);
      } else {
        emit(UpdatePanelsFailure(message: response.msg));
      }
    } catch (e) {
      // --- FIX START: Handle server success with missing data ---
      if (e.toString().contains("SERVER_UPDATED_BUT_NO_DATA")) {
        // 1. Manually construct map of changes
        Map<String, dynamic> changes = {};
        for (int i = 0; i < keys.length; i++) {
          changes[keys[i]] = values[i];
        }

        // 2. Update local cache immediately
        final updated = await _updateLocalPanel(panelId, changes);

        if (updated != null) {
          emit(
            UpdatePanelsSuccess(
              msg: "Updated Successfully",
              panelData: updated,
            ),
          );
        }

        // 3. Force refresh from server (since server saved it)
        getPanel(userId: userId);
        return; // Exit here. Do NOT do offline sync.
      }
      // --- FIX END ---

      try {
        Map<String, dynamic> changes = {};
        for (int i = 0; i < keys.length; i++) {
          changes[keys[i]] = values[i];
        }

        final updated = await _updateLocalPanel(panelId, changes);

        if (updated != null) {
          if (panelId > 0) {
            for (int i = 0; i < keys.length; i++) {
              await _addPendingAction(PENDING_UPDATES_KEY, {
                'id': panelId,
                'key': keys[i],
                'value': values[i],
              });
            }
          }
          emit(UpdatePanelsSuccess(msg: "Updated Offline", panelData: updated));
          getPanel(userId: userId);
        } else {
          emit(
            UpdatePanelsFailure(
              message: "Failed to update offline (Panel not found)",
            ),
          );
        }
      } catch (innerE) {
        emit(UpdatePanelsFailure(message: "Offline update failed: $innerE"));
      }
    }
  }

  // ... [addPanel and deletePanel omitted for brevity, keep as is] ...
  void addPanel({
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
    required bool is_ip_gsm_panel,
    required bool is_ip_panel,
    required String ip_address,
    required String port_no,
    required String static_ip_address,
    required String static_port_no,
    required String password,
    // G4 panels get their number from the server, so they pass none.
    String panel_acc_no = '',
    required String mac_id,
    required String version,
    String imei = '',
  }) async {
    // G4 = pnl_type 4GCOM (price-list MG4 models) or an older G4 name.
    if (panelType == fourGComPanelType || fourGComPanels.contains(panelName)) {
      await _addFourGPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        imei: imei,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        address: address,
        cOn: cOn,
        password: password,
      );
      return;
    }

    emit(PanelLoading());
    try {
      final response = await panelRepo.addPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: mobileNumberSubId,
        mobileNumber1: mobileNumber1,
        mobileNumber2: mobileNumber2,
        mobileNumber3: mobileNumber3,
        mobileNumber4: mobileNumber4,
        mobileNumber5: mobileNumber5,
        mobileNumber6: mobileNumber6,
        mobileNumber7: mobileNumber7,
        mobileNumber8: mobileNumber8,
        mobileNumber9: mobileNumber9,
        mobileNumber10: mobileNumber10,
        address: address,
        cOn: cOn,
        ip_address: ip_address,
        port_no: port_no,
        static_ip_address: static_ip_address,
        static_port_no: static_port_no,
        password: password,
        is_ip_panel: is_ip_panel,
        is_ip_gsm_panel: is_ip_gsm_panel,
        panel_acc_no: panel_acc_no,
        mac_id: mac_id,
        version: version,
      );

      if (response.status) {
        emit(AddPanelSuccess(message: response.msg));
        getPanel(userId: userId);
      } else {
        emit(AddPanelFailure(message: response.msg));
      }
    } catch (e) {
      final tempPanel = PanelData(
        pnlId: -DateTime.now().millisecondsSinceEpoch,
        usrId: userId,
        appType: 'fogshield',
        panelType: panelType,
        panelName: panelName,
        siteName: site,
        siteAddress: address,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: mobileNumberSubId,
        mobileNumber1: mobileNumber1,
        mobileNumber2: mobileNumber2,
        mobileNumber3: mobileNumber3,
        mobileNumber4: mobileNumber4,
        mobileNumber5: mobileNumber5,
        mobileNumber6: mobileNumber6,
        mobileNumber7: mobileNumber7,
        mobileNumber8: mobileNumber8,
        mobileNumber9: mobileNumber9,
        mobileNumber10: mobileNumber10,
        cOn: cOn,
        ipAdd: ip_address,
        portNo: port_no,
        staticIp: static_ip_address,
        staticPort: static_port_no,
        pass: password,
        isIpPanel: is_ip_panel,
        isIpGsmPanel: is_ip_gsm_panel,
        pnlAccNo: panel_acc_no,
        pnlMac: mac_id,
        pnlVer: version,
        pnlLineNo: '',
        pnlRcvrNo: '',
        usr1: '',
        usr2: '',
        usr3: '',
        usr4: '',
      );

      await _addToPendingList(PENDING_ADDS_KEY, tempPanel);
      emit(AddPanelSuccess(message: "Saved Offline."));
      getPanel(userId: userId);
    }
  }

  // ===========================================================================
  // G4 (4GCOM) ADD + PROVISIONING
  // ===========================================================================
  // Order (docs/G4_MQTT_FLOW.md → "Add Device Details → Save device"):
  //   1. MQTT handshake (000)        – nothing saved on failure
  //   2. Server addPanel (4GCOM)     – returns panelAccNo + pnlId
  //   3. Write + read back Device ID (013/01)
  //   4. Write + read back Admin number (008)
  //   5. Write + read back Destination IP (013/02)
  // Any failure after step 2 deletes the server record (rollback).
  // Unlike other panels, a G4 panel is never saved offline.
  Future<void> _addFourGPanel({
    required String userId,
    required String panelType,
    required String panelName,
    required String site,
    required String imei,
    required String panelSimNumber,
    required String adminCode,
    required String adminMobileNumber,
    required String address,
    required String cOn,
    required String password,
  }) async {
    emit(PanelLoading());
    final formattedPassword = password.startsWith("00")
        ? password
        : "00$password";
    final repo = fourGRepository;
    if (repo == null) {
      emit(AddPanelFailure(message: "MQTT service not available"));
      return;
    }

    // 1. Handshake
    bool mqttConnected = false;
    try {
      AppLogger.d("🚀 Starting MQTT handshake");
      mqttConnected = await repo.connectPanel(
        imei: imei,
        passcode: formattedPassword,
      );
    } catch (e) {
      AppLogger.d("MQTT handshake error: $e");
    }
    AppLogger.d("MQTT Result: $mqttConnected");
    if (!mqttConnected) {
      emit(AddPanelFailure(message: "Device MQTT handshake failed"));
      return;
    }

    // 2. Server record
    final AddPanelResponse response;
    try {
      response = await panelRepo.addPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: "0",
        mobileNumber1: "0000000000",
        mobileNumber2: "0000000000",
        mobileNumber3: "0000000000",
        mobileNumber4: "0000000000",
        mobileNumber5: "0000000000",
        mobileNumber6: "0000000000",
        mobileNumber7: "0000000000",
        mobileNumber8: "0000000000",
        mobileNumber9: "0000000000",
        mobileNumber10: "0000000000",
        address: address,
        cOn: cOn,
        ip_address: "",
        port_no: "",
        static_ip_address: "",
        static_port_no: "",
        password: formattedPassword,
        is_ip_panel: false,
        is_ip_gsm_panel: false,
        panel_acc_no: "",
        mac_id: "",
        version: "",
        imei: imei,
      );
    } catch (e) {
      emit(AddPanelFailure(message: e.toString()));
      return;
    }

    if (!response.status) {
      emit(
        AddPanelFailure(
          message: response.msg.isNotEmpty ? response.msg : "Add Device failed",
        ),
      );
      return;
    }
    AppLogger.d("PANEL ACC NO: ${response.panelAccNo}");
    AppLogger.d("PANEL DB ID: ${response.pnlId}");

    Future<void> rollback(String message) async {
      try {
        final pnlId = response.pnlId ?? await _findPanelIdByImei(userId, imei);
        if (pnlId != null) {
          // The add never completed: remove the row for good.
          await panelRepo.deletePanel(userId, pnlId, permanent: true);
          AppLogger.d("✅ Rollback completed");
        } else {
          AppLogger.w("⚠️ Rollback skipped: pnl_id not found for IMEI $imei");
        }
      } catch (e) {
        AppLogger.w("⚠️ Rollback failed: $e");
      }
      emit(AddPanelFailure(message: message));
    }

    final panelAccNo = response.panelAccNo ?? '';
    if (panelAccNo.isEmpty) {
      await rollback("Server did not return a Device ID. Device removed.");
      return;
    }

    try {
      // 3. Device ID
      AppLogger.d("📤 Assigning Panel ID: $panelAccNo");
      await repo.assignPanelId(
        imei: imei,
        passcode: formattedPassword,
        panelId: panelAccNo,
      );
      String idOf(String? reply) {
        var id = reply ?? "";
        if (id.contains('\$')) {
          final parts = id.split('\$');
          if (parts.length >= 7) id = parts[6];
        }
        return id;
      }

      final readBackId = await _readBack(
        () => repo.readPanelId(imei: imei, passcode: formattedPassword),
        (r) => idOf(r) == panelAccNo,
      );
      AppLogger.d("READ BACK PANEL ID: $readBackId");
      if (idOf(readBackId) != panelAccNo) {
        await rollback("Device ID verification failed. Device removed.");
        return;
      }

      // 4. Admin number
      AppLogger.d("📤 Assigning Admin Number...");
      await repo.assignAdminNumber(
        imei: imei,
        passcode: formattedPassword,
        adminNumber: adminMobileNumber,
      );
      final telephoneResponse = await _readBack(
        () =>
            repo.readTelephoneSettings(imei: imei, passcode: formattedPassword),
        (r) => r != null && r.contains(adminMobileNumber.trim()),
      );
      if (telephoneResponse == null) {
        await rollback("Unable to verify Admin Number. Device removed.");
        return;
      }
      if (!telephoneResponse.contains(adminMobileNumber.trim())) {
        AppLogger.d("❌ Admin Number Verification Failed: $telephoneResponse");
        await rollback("Admin Number verification failed. Device removed.");
        return;
      }

      // 5. Destination IP
      await repo.assignDestinationSettings(
        imei: imei,
        passcode: formattedPassword,
      );
      const expectedIp = "182.73.129.27";
      const expectedPort = "05600";
      final destinationResponse = await _readBack(
        () => repo.readDestinationSettings(
          imei: imei,
          passcode: formattedPassword,
        ),
        (r) => r != null && r.contains(expectedIp) && r.contains(expectedPort),
      );
      if (destinationResponse == null) {
        await rollback(
          "Unable to verify destination settings. Device removed.",
        );
        return;
      }
      if (!destinationResponse.contains(expectedIp) ||
          !destinationResponse.contains(expectedPort)) {
        await rollback("Destination verification failed. Device removed.");
        return;
      }
      AppLogger.d("✅ Destination Verified");
    } catch (e) {
      await rollback(e.toString());
      return;
    }

    emit(AddPanelSuccess(message: response.msg, panelAccNo: panelAccNo));
    getPanel(userId: userId);
  }

  Future<int?> _findPanelIdByImei(String userId, String imei) async {
    final panels = await panelRepo.getPanels(userId);
    if (!panels.status) return null;
    for (final p in panels.panelsData) {
      if (p.panelImei.trim() == imei.trim()) return p.pnlId;
    }
    return null;
  }

  void deletePanel({required String userId, required int panelId}) async {
    emit(PanelLoading());
    try {
      final response = await panelRepo.deletePanel(userId, panelId);
      if (response.status) {
        emit(DeletePanelsSuccess(msg: 'Panel Deleted Successfully'));
        getPanel(userId: userId);
      } else {
        emit(DeletePanelsFailure(message: 'Error deleting panel'));
      }
    } catch (e) {
      if (panelId < 0) {
        await _removeFromPendingList(PENDING_ADDS_KEY, panelId);
      } else {
        await _removeFromCache(panelId);
        await _addPendingAction(PENDING_DELETES_KEY, {'id': panelId});
      }
      emit(DeletePanelsSuccess(msg: 'Deleted Offline'));
      getPanel(userId: userId);
    }
  }

  // ===========================================================================
  // 5. GENERAL UPDATE
  // ===========================================================================
  void updatePanelData({
    required String userId,
    required int panelId,
    required String key,
    required String value,
  }) async {
    emit(PanelLoading());
    try {
      final response = await panelRepo.updatePanelData(
        userId,
        panelId,
        key,
        value,
      );
      if (response.status && response.panelData != null) {
        emit(
          UpdatePanelsSuccess(
            msg: response.msg,
            panelData: response.panelData!,
          ),
        );
        getPanel(userId: userId);
      } else if (!response.status) {
        emit(UpdatePanelsFailure(message: response.msg));
      }
    } catch (e) {
      // --- FIX START: Handle server success with missing data ---
      if (e.toString().contains("SERVER_UPDATED_BUT_NO_DATA")) {
        // 1. Update local cache immediately
        final updated = await _updateLocalPanel(panelId, {key: value});

        if (updated != null) {
          emit(
            UpdatePanelsSuccess(
              msg: "Updated Successfully",
              panelData: updated,
            ),
          );
        }

        // 2. Force refresh from server
        getPanel(userId: userId);
        return; // Exit here. Do NOT do offline sync.
      }
      // --- FIX END ---

      final updated = await _updateLocalPanel(panelId, {key: value});
      if (updated != null) {
        if (panelId > 0) {
          await _addPendingAction(PENDING_UPDATES_KEY, {
            'id': panelId,
            'key': key,
            'value': value,
          });
        }
        emit(UpdatePanelsSuccess(msg: "Updated Offline", panelData: updated));
        getPanel(userId: userId);
      } else {
        emit(UpdatePanelsFailure(message: "Failed to update offline"));
      }
    }
  }

  // ... [Rest of the file remains unchanged: _syncAllPendingActions, _updateLocalPanel, etc.] ...
  // Two refreshes at once (e.g. the list screen + the refresh after an
  // offline add) must not both replay the offline queue: each would read the
  // same pending items and send them twice (duplicate panels on the server).
  // A second caller waits for the sync already running instead.
  Future<void>? _syncInFlight;

  Future<void> _syncPendingOnce(String userId) {
    return _syncInFlight ??= _syncAllPendingActions(
      userId,
    ).whenComplete(() => _syncInFlight = null);
  }

  Future<void> _syncAllPendingActions(String userId) async {
    // 1. Sync Adds
    final adds = await _getPendingList(PENDING_ADDS_KEY);
    List<PanelData> remAdds = [];
    for (var p in adds) {
      try {
        final res = await panelRepo.addPanel(
          userId: userId,
          panelType: p.panelType,
          panelName: p.panelName,
          site: p.siteName,
          panelSimNumber: p.panelSimNumber,
          adminCode: p.adminCode,
          adminMobileNumber: p.adminMobileNumber,
          mobileNumberSubId: p.mobileNumberSubId,
          mobileNumber1: p.mobileNumber1,
          mobileNumber2: p.mobileNumber2,
          mobileNumber3: p.mobileNumber3,
          mobileNumber4: p.mobileNumber4,
          mobileNumber5: p.mobileNumber5,
          mobileNumber6: p.mobileNumber6,
          mobileNumber7: p.mobileNumber7,
          mobileNumber8: p.mobileNumber8,
          mobileNumber9: p.mobileNumber9,
          mobileNumber10: p.mobileNumber10,
          address: p.siteAddress,
          cOn: p.cOn,
          ip_address: p.ipAdd,
          port_no: p.portNo,
          static_ip_address: p.staticIp,
          static_port_no: p.staticPort,
          password: p.pass,
          is_ip_panel: p.isIpPanel,
          is_ip_gsm_panel: p.isIpGsmPanel,
          panel_acc_no: p.pnlAccNo,
          mac_id: p.pnlMac,
          version: p.pnlVer,
        );
        if (!res.status) remAdds.add(p);
      } catch (e) {
        remAdds.add(p);
      }
    }
    await _savePendingList(PENDING_ADDS_KEY, remAdds);

    // 2. Sync Deletes
    final dels = await _getPendingActions(PENDING_DELETES_KEY);
    List<Map<String, dynamic>> remDels = [];
    for (var d in dels) {
      try {
        await panelRepo.deletePanel(userId, d['id']);
      } catch (e) {
        remDels.add(d);
      }
    }
    await _savePendingActions(PENDING_DELETES_KEY, remDels);

    // 3. Sync Updates
    final upds = await _getPendingActions(PENDING_UPDATES_KEY);
    List<Map<String, dynamic>> remUpds = [];
    for (var u in upds) {
      try {
        if (u.containsKey('endpoint') && u['endpoint'] == 'updateAdminCode') {
          await panelRepo.updateAdminCode(userId, u['id'], u['adminCode']);
        } else {
          await panelRepo.updatePanelData(
            userId,
            u['id'],
            u['key'],
            u['value'],
          );
        }
      } catch (e) {
        remUpds.add(u);
      }
    }
    await _savePendingActions(PENDING_UPDATES_KEY, remUpds);
  }

  // --- Local Database Helpers ---
  Future<PanelData?> _updateLocalPanel(
    int panelId,
    Map<String, dynamic> changes,
  ) async {
    // Check Pending Adds
    List<PanelData> pending = await _getPendingList(PENDING_ADDS_KEY);
    int idx = pending.indexWhere((p) => p.pnlId == panelId);
    if (idx != -1) {
      // Logic for editing a panel that hasn't hit the server yet
      return pending[idx];
    }

    // Check Cache
    final str = await SharedPreferenceHelper.getString(CACHED_PANELS_KEY);
    if (str != null) {
      List<dynamic> list = json.decode(str);
      List<PanelData> panels = list.map((e) => PanelData.fromJson(e)).toList();
      int cIdx = panels.indexWhere((p) => p.pnlId == panelId);
      if (cIdx != -1) {
        Map<String, dynamic> target = list[cIdx];
        changes.forEach((k, v) => target[k] = v);
        list[cIdx] = target;
        await SharedPreferenceHelper.setString(
          CACHED_PANELS_KEY,
          json.encode(list),
        );
        return PanelData.fromJson(target);
      }
    }
    return null;
  }

  Future<void> _removeFromCache(int panelId) async {
    final str = await SharedPreferenceHelper.getString(CACHED_PANELS_KEY);
    if (str != null) {
      List<dynamic> list = json.decode(str);
      list.removeWhere((i) => i['pnl_id'] == panelId);
      await SharedPreferenceHelper.setString(
        CACHED_PANELS_KEY,
        json.encode(list),
      );
    }
  }

  Future<void> _cachePanels(List<PanelData> panels) async {
    await SharedPreferenceHelper.setString(
      CACHED_PANELS_KEY,
      json.encode(panels.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<PanelData>> _getPendingList(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? (json.decode(str) as List).map((e) => PanelData.fromJson(e)).toList()
        : [];
  }

  Future<void> _addToPendingList(String key, PanelData item) async {
    List<PanelData> list = await _getPendingList(key);
    list.insert(0, item);
    await _savePendingList(key, list);
  }

  Future<void> _savePendingList(String key, List<PanelData> list) async {
    await SharedPreferenceHelper.setString(
      key,
      json.encode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _removeFromPendingList(String key, int id) async {
    List<PanelData> list = await _getPendingList(key);
    list.removeWhere((p) => p.pnlId == id);
    await _savePendingList(key, list);
  }

  Future<List<Map<String, dynamic>>> _getPendingActions(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? List<Map<String, dynamic>>.from(json.decode(str))
        : [];
  }

  Future<void> _addPendingAction(String key, Map<String, dynamic> item) async {
    List<Map<String, dynamic>> list = await _getPendingActions(key);
    list.add(item);
    await _savePendingActions(key, list);
  }

  Future<void> _savePendingActions(
    String key,
    List<Map<String, dynamic>> list,
  ) async {
    await SharedPreferenceHelper.setString(key, json.encode(list));
  }
}
