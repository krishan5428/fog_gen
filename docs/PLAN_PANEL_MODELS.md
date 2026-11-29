# Plan: add panel by price-list model

Source: *FogShield Price List (Trade and MRP, Jan 2026)*. Flow follows
[WORKING_WITH_CLAUDE.md](WORKING_WITH_CLAUDE.md).

## 5W + H

| | |
|---|---|
| **What** | "Add panel" offers the price-list models (FogShield Pro ×8, Nexus ×4) instead of Pro / Nexus / Edge, and each model opens the right form |
| **Why** | Size and model code (MG4I / MG4) were never recorded, and a model without IP (MG4) was sent to the IP form |
| **Where** | App: panel type dialog, add forms, panel cubit/repo. Server: `add_panel.php`, `tbl_panel_fogshield` |
| **Who** | Users adding new FogShield panels. Owner signs off |
| **How (done)** | All 12 models open the right form and save name + model code; old panels unchanged; tests pass; checked on a real MG4I and MG4 |

## Decisions (owner, 2026-11-29)

1. Pick product (Pro / Nexus), then model (size + MG4I / MG4).
2. **MG4I** (IP + GSM) → the existing IP form: connect over IP, 2 SMS, IP first with SMS fallback.
3. **MG4** (4G) → the G4 MQTT form (IMEI), SMS fallback for quick actions.
4. Saved: `panel_name` "FogShield Pro 4590 cu ft (MG4I)" (name + size + type) and `pnl_model` "SEC FSG1A MG4I".
5. FogShield has only two products, Pro and Nexus. "FogShield Edge" was never a product (the app listed it by mistake) and is removed; so are the 3 FireNex G4 fire panels. Panels already added keep working.
6. Nexus intrusion / SOS screens: not now.
7. Accessories (fluid bags, stands, batteries, AVR) are not panels.

## Phase 1 — model list and add flow (this change)

- [x] 1.1 `lib/constants/fogshield_models.dart`: the 12 models (product, code, size, IP or 4G), names unique.
- [x] 1.2 Panel type dialog: product → model list; MG4I → `AddPanelFormScreen`, MG4 → `AddMqttPanelPage`.
- [x] 1.3 G4 save path chosen by `pnl_type = 4GCOM` (not by name), so MG4 models take it.
- [x] 1.4 App sends `pnl_model` for a price-list model; old names send none.
- [x] 1.5 Server: `sql/004_panel_model.sql` adds `pnl_model`, widens `panel_name` if short; `add_panel.php` stores `pnl_model`.
- [x] 1.6 Tests: catalog, dialog routing, cubit routing, repo payload, PHP insert.
- Gate: analyzer clean, all tests pass.
- Sign-off: ____ / ____ / ____

## Phase 2 — live check

- [ ] 2.1 Deploy: **run 004 first** (done 2026-11-29: panel_name varchar(100), pnl_model varchar(30), both nullable), then upload `add_panel.php` (done 2026-11-29, checked: file loads, validation answers), then the app build.
- [ ] 2.2 Add one MG4I (IP) and one MG4 (4G) panel on real hardware; trigger fog; check the alert.
- Gate: both work end to end; logs agree.
- Sign-off: ____ / ____ / ____

## Open question (needs the hardware team)

- MG4 over MQTT: is the fog trigger the same G4 packet the app sends today (the FireNex output
  commands behind EVACUATE / ALARM RESET / SILENCE)? The G4 card shows those FireNex actions as they
  are. If the fog generator needs a different command, that is a Phase 3.

## Rollback

- App: revert the commits; old app builds keep working (they never send `pnl_model`).
- Server: `add_panel.php` previous version. `pnl_model` is a nullable column: leaving it is harmless;
  drop it only if needed: `ALTER TABLE dbo.tbl_panel_fogshield DROP COLUMN pnl_model;`.

## Change log

- 2026-11-29 — Plan written from the owner's answers.
- 2026-11-29 — Phase 1 built. Tests: Flutter 225 (11 new), PHP 86 + 24; analyzer 0 errors / 0 warnings. New tests failed before the change. Not yet deployed.
- 2026-11-29 — 004 run on SecuricoApp (owner's screenshot): panel_name varchar(100) NULL, pnl_model varchar(30) NULL. Owner: only Pro and Nexus exist; Edge was never a product.
- 2026-11-29 — add_panel.php uploaded. Read-only checks: no-usr_id, unknown type, G4 without IMEI and GET are all refused correctly; get_panels answers. A real add with pnl_model still to be done from the app.
