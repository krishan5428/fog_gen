# Pending tasks

Open issues found so far, most important first. Each one is a separate piece of
work under [WORKING_WITH_CLAUDE.md](WORKING_WITH_CLAUDE.md): plan → tests → fix →
live check. Tick the box and add the commit when it is done.

Last updated: 2026-12-14.

## 0. Server deploy — Phase 2 login (planned 2026-12-10, afternoon)

Commits `fb1ce9c` (SQL) and `1ec4b15` (PHP) are pushed but not on the
server yet. Do the steps **in this order**. If the SQL is missing, login
breaks; if `jwt_secret` is missing, login returns 500.

- [ ] **Backup** the current `app_services/fogshield/` folder on the server
  and the `tbl_fogshield_users` / `tbl_fogshield_device_tokens` tables.
- [ ] **Run SQL** on `SecuricoApp`: `sql/001_create_tables.sql`, then
  `sql/005_sessions_and_audit.sql`. Both are safe to re-run. The check
  `SELECT` at the end must list the new columns and tables.
  - Before 005: check that no row has `password` NULL, and that the column
    is not `VARCHAR(MAX)` (005 turns it into `VARCHAR(255) NOT NULL`).
- [ ] **Set `jwt_secret`** in the server's `fogshield/config.php` (32+
  chars): `php -r "echo bin2hex(random_bytes(32));"`. Never commit it.
- [ ] **Upload PHP** to `app_services/fogshield/`: new `auth.php`,
  `refresh_device_token.php`; changed `login.php`, `logout.php`,
  `get_panels.php`, `add_panel.php`, `update_panel.php`, `delete_panel.php`,
  `fetch_logs.php`, `add_vendor.php`, `get_vendors.php`, `del_vendor.php`,
  `update_user.php`, `del_user.php`.
- [ ] **Live check:**
  - Old app: login, panel list, logout still work (fallback to `usr_id`).
  - New app: login returns a `token`; panel list works; logout revokes it.
  - 5 wrong passwords → 429 "Too many wrong passwords"; a row appears in
    `tbl_fogshield_audit_log`.
  - The fogshield log has no `ERROR: Could not issue session`.
- [ ] **Then** release the new app build (commits `69a69f9`, `d20e320`).

## 1. Security (high)

- [ ] **Signup can take over an account.** `fogshield/signup.php` updates the
  name, email and password of an existing mobile number with no check (no
  OTP). Same in FireNex. Fix: reject an existing mobile.
- [ ] **No endpoint checks the login token (JWT).** Any request with a
  `usr_id` can read panels (with passwords), change a user's password
  (`update_user.php`), or update or delete panels. Same in FireNex. Fix:
  verify the JWT and take `usr_id` from it.
- [ ] **Passwords are stored in plain text** and emailed by forgot password.
  Planned for later: hash them, and send a reset link instead.
- [ ] **FireNex logs are public on the web**, and the FireNex G4 log contains
  the G4 secret. Then **rotate the G4 secret**, together with the MQTT bridge.
- [ ] **Phase 4.1b — Server/Infra Secret Rotation & Audio HTTPS** *(app/repo prep done 14/12/2026)*:
  1. **G4 secret rotation (coordinated):** Generate a random secret (`openssl rand -hex 32`), set it on the **MQTT bridge** AND in **both** `app_services/fogshield/config.php` (`'g4_secret'` or `FOGSHIELD_G4_SECRET` IIS env var) and the shared root/sibling routers (`app_services/mqtt_4gcom_alert.php`, `firenex/`, `connect/`) at the same time so live 4GCOM alerts are never dropped.
  2. **SMTP / AMS rotation & IIS env vars:** Move `'smtp_pass'`, `'ams_auth'`, `'g4_secret'`, and `'jwt_secret'` into `FOGSHIELD_*` IIS/FastCGI environment variables (`config_loader.php` now checks `FOGSHIELD_<UPPER_KEY>` first), then rotate the Gmail app password and AMS Basic auth token.
  3. **`devicecloudlink.com:6001` HTTPS:** Install a valid TLS certificate / HTTPS reverse proxy on `devicecloudlink.com` (currently IIS 8.5 serves plain HTTP on port 6001 and resets/fails TLS on 443/6001), then update `WebUrlConstants.audioCloudBaseUrl` (`lib/core/api/web_url_constants.dart`) to `https://...` (or pass `--dart-define=AUDIO_CLOUD_BASE_URL=https://...`).

## 2. Panel control (needs the hardware team)

- [x] **SR1: the Home card and the control page drive different outputs.**
  *Closed 14/12/2026, no change: on purpose. The same product is used this
  way and the card actions serve another task.* Checked against the
  Connect X SR1 module (packet `007`: `000` = sounder 0/1/2, `001`–`003` =
  AUTO 1–3):

  | Action | Control page | Home card |
  |---|---|---|
  | Fogger trigger | `007/002/3` (AUTO 2) | `007/001/3` (AUTO 1) |
  | Alarm reset | `007/000/4` | `007/002/3` (AUTO 2) |
  | Sounder off | `007/000/2` (ack) | `007/003/3` (AUTO 3) |

- [x] **"FLUID: LOW" never shows.** *(Fixed 14/12/2026: `input_controls_widget.dart` now checks `"ARM ALERT"`, matching `PanelSR1ViewModel`.)*
- [ ] **SR1 zone statuses are not shown.** Inputs 1–4 are read (10 states)
  but there is no zone list; Inputs 2 and 4 are never shown.
- [ ] **G4 dashboard says "FIRE"** for an alarmed zone (FireNex wording). Pick
  the FogShield word.
- [ ] **G4 (MG4): which output does what is unconfirmed.** Card and
  dashboard agree: Trigger Fogger = Output 1 (`012$081`), Alarm Reset =
  Output 2 (`082`), Sounder Off = Output 3 (`083`), each ON for 9 s then
  OFF. The packet format matches Connect X and the 4GCOM reference, but the
  meaning was copied from FireNex (Evacuate / Abort / Silence). Ask the
  hardware team what Output 1–3 drive on the MG4 FogShield panel.
- [ ] **G4: the app re-enables disabled outputs on its own.** The dashboard
  (on connect, Outputs 1–3) and each card action write packet `011` with
  ENABLED=1 when an output is disabled. Connect X does not: it shows
  "DISABLE" and leaves it. An installer's choice gets undone. Decide: keep,
  or stop and tell the user the output is disabled.
- [ ] **G4 SMS fallback: no 9 s pulse.** `OUTPUT n ON` and `OUTPUT n OFF`
  go out back to back (`send_sms.dart` has no wait), while MQTT holds the
  output ON for 9 s. A fog trigger by SMS may be too short. Ask the hardware
  team how long it must stay ON.
- [x] **G4 card confirm text says "SEND SMS"** for Alarm Reset and Sounder Off *(Fixed 14/12/2026: G4/IP cards in `panel_item.dart` ask to reset the alarm / turn off the sounder; only GSM-only panels mention SEND SMS.)*
- [ ] **NLS800 / NLR800** arrive as "Unknown Panel Event". Get their names.

## 3. Alerts and data

- [ ] **SR1 account number (paused).** When the app does not read the panel's
  account number, the server makes one up, so that panel's alerts never reach
  FogShield (seen on panel 200, number 200351).
- [ ] **Alerts keep going after an account is deleted.** `del_user.php` only
  sets `STOP`; tokens, panels and routes stay.
- [ ] **Adding a panel is not one transaction.** If the route
  (`tbl_pnl_map`) fails, the app still says "added" and alerts never arrive;
  two adds at the same moment can get the same number.
- [ ] **Setup script is incomplete.** `001_create_tables.sql` does not cover
  `tbl_fogshield_users` / `tbl_fogshield_device_tokens`; no UNIQUE on mobile.
- [ ] **Deleting a panel deletes its whole alert history.**
- [ ] **One phone, two users:** a phone that never logged out gets both users'
  alerts.
- [ ] **Root `sync_panel_log.php` has no `file_exists()` check.** Shared
  production file: needs sign-off before changing.

## 4. App

- [ ] **Panel share and admin-transfer invites in the bell.** In FireNex the
  bell list shows only these invites (accept / reject). FogShield has no panel
  sharing yet, so this waits for that feature.
- [ ] **Bell notifications are kept only on the phone.** The list (newest 100
  per user) lives on the device, so a new phone or a reinstall starts empty.
  Fix: a server endpoint that returns the user's last 100 alerts, and the bell
  reads from it.
- [ ] **iPhone, app closed:** iOS shows the push itself, and it joins the bell
  list only when the user taps it to open the app. Same fix as above.
- [ ] **`edit_panel.dart` is no longer used** (the details page edits in place).
  Remove it.
- [x] **Version:** bumped to `2.0.1+17` in `pubspec.yaml` (was `2.0.0+16`) before the next store build.

## 5. Live tests (need real devices)

- [ ] G4 alert push, and Android notification with the app in the background
  or closed.
- [ ] SR1 alert end to end, and AMS forwarding.
- [ ] Add an MG4I (IP) panel on real hardware.
- [ ] Quick actions on the new cards, on both an IP and a G4 panel.
- [ ] Bell notifications: send an event from a device with the app open, in
  the background and closed; check the count and the list (Android and iPhone).

## 6. Housekeeping

- [ ] Drop the backup tables `bak_imei4810_*` after 7 Dec 2026.
- [ ] Fill in the sign-off lines in the plan files.
- [ ] `run_handler_tests.php` needs `app_services/firenex/` next to it (not in
  git).
