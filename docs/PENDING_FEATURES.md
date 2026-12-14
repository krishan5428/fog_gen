# Pending Features — FogShield

Future feature enhancements deferred from active rollout phases.

Last updated: 2026-12-14.

---

## 1. Panel Online / Offline State (`last_seen`) *(moved from `PLAN_UI_FLOW.md` UI-2.3)*

Currently the Home `PanelCard` (`lib/presentation/widgets/panel_item.dart`) displays only the **Last alert** line (`_LastAlertLine`) and cannot indicate whether a panel is actively online or offline.

- [ ] **Backend (`app_services/fogshield/`):**
  - Track/derive each panel's latest heartbeat/packet timestamp (`last_seen`) from G4 (`tbl_fogshield_4gcom_panel_state` / `mqtt_4gcom_alert.php`) and SR1 (`tbl_gbl_logs` / `sync_panel_log.php`).
  - Expose `last_seen` (and/or computed online threshold) in `get_panels.php`.
- [ ] **App (`lib/`):**
  - Add `lastSeen` to `PanelData` parsing (`lib/core/data/pojo/`).
  - Show an **Online / Offline** indicator on `PanelCard` (`lib/presentation/widgets/panel_item.dart`) based on recent heartbeat threshold, with unit/widget tests.
