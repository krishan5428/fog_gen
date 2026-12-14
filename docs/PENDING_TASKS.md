# Pending tasks

Open issues found so far, most important first. Each one is a separate piece of
work under [WORKING_WITH_CLAUDE.md](WORKING_WITH_CLAUDE.md): plan → tests → fix →
live check. Tick the box and add the commit when it is done.

Last updated: 2026-12-14.

## 0. Server deploy — Phase 2 + 3 (**rolled back 14/12/2026**)

Deployed on 14/12 and then **rolled back the same day**. The new PHP needs a
login token, but the store app 2.0.0 sends none, so live users got 401 on
panels, logs and vendors. Forgot password and signup also broke, because the
old app has no OTP screens.

The server now runs commit `252254a` again (the 30 Nov / 4 Dec API). Before
the rollback, 0 passwords had been bcrypt-hashed. The 10 new files were
deleted and give 404, and `get_panels` works again with `usr_id` (checked
14/12). Tables 005, 006 and 007 and the new `config.php` stay; the old code
ignores them.

- [ ] **Make the new backend work with both apps** before any re-upload:
  - token optional, with a fallback to `usr_id`, behind a `config.php`
    switch `auth_strict` (off);
  - signup without OTP for the old app, still rejecting a registered mobile;
  - forgot password for the old app (email a new temporary password);
  - PHP tests for "old app" and "new app" on every endpoint.
- [ ] **Take a server backup** of `fogshield/` before the next upload.
- [ ] Turn `auth_strict` on only after 2.0.1 is out and `min_version` is 2.0.1.

The steps below are from the first deploy; redo them for the next one.

- [ ] **Backup** *(confirm it was taken before the 14/12 upload)* the current `app_services/fogshield/` folder on the server
  and the `tbl_fogshield_users` / `tbl_fogshield_device_tokens` tables.
- [ ] **Run SQL** *(006 + 007 done 14/12/2026 with all 4 indexes; confirm
  001 + 005 were run too, e.g. `tbl_fogshield_sessions` exists)* on
  `SecuricoApp`: `sql/001_create_tables.sql`, then
  `sql/005_sessions_and_audit.sql`. Both are safe to re-run. The check
  `SELECT` at the end must list the new columns and tables.
  - Before 005: check that no row has `password` NULL, and that the column
    is not `VARCHAR(MAX)` (005 turns it into `VARCHAR(255) NOT NULL`).
- [x] **Set `jwt_secret`** *(done 14/12/2026: `health.php` →
  `jwt_configured: true`)* in the server's `fogshield/config.php` (32+
  chars): `php -r "echo bin2hex(random_bytes(32));"`. Never commit it.
- [x] **Upload PHP** *(done 14/12/2026: all 27 changed files, incl. the
  Phase 3 OTP / notifications / health files)* to `app_services/fogshield/`: new `auth.php`,
  `refresh_device_token.php`; changed `login.php`, `logout.php`,
  `get_panels.php`, `add_panel.php`, `update_panel.php`, `delete_panel.php`,
  `fetch_logs.php`, `add_vendor.php`, `get_vendors.php`, `del_vendor.php`,
  `update_user.php`, `del_user.php`.
- [ ] **Live check** *(server side done 14/12/2026: health OK, endpoints
  give 405 on GET and 401 without a token; phone steps in
  [LIVE_CHECK_2026-12-14.md](LIVE_CHECK_2026-12-14.md))*:
  - Old app: login, panel list, logout still work (fallback to `usr_id`).
  - New app: login returns a `token`; panel list works; logout revokes it.
  - 5 wrong passwords → 429 "Too many wrong passwords"; a row appears in
    `tbl_fogshield_audit_log`.
  - The fogshield log has no `ERROR: Could not issue session`.
- [ ] **Then** release the new app build (`2.0.1+17`).

## 1. Security (high)

- [x] **Signup can take over an account.** *(Fixed 14/12/2026, `7aa6de1`:
  signup needs an email OTP and an ACTIVE mobile gets 409, before the code
  is sent and again on signup. PHP tests cover both.)* `fogshield/signup.php` updates the
  name, email and password of an existing mobile number with no check (no
  OTP). Same in FireNex. Fix: reject an existing mobile.
- [x] **No endpoint checks the login token (JWT).** *(Fixed 14/12/2026,
  `7aa6de1`: panels, logs, vendors, notifications, update_user and logout
  call `requireUser($con, true)` and take `usr_id` from the token; live
  check: no token → 401. `del_user.php` is not strict but needs the
  password.)* Any request with a
  `usr_id` can read panels (with passwords), change a user's password
  (`update_user.php`), or update or delete panels. Same in FireNex. Fix:
  verify the JWT and take `usr_id` from it.
- [x] **Passwords are stored in plain text** and emailed by forgot password.
  *(Fixed 14/12/2026, `7aa6de1`: bcrypt on signup / change / reset; an old
  plain-text password is upgraded to bcrypt at its next login. Forgot
  password emails a 6-digit code, never the password. Sends limited and
  6+ chars enforced: `9f935e3`.)*
  - [ ] Users who never log in again keep a plain-text password. Optional:
    later, force a reset for rows that are still not `$2y$`.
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
- [x] **Alerts keep going after an account is deleted.** *(Fixed 14/12/2026,
  `7aa6de1`: `del_user.php` sets `STOP`, revokes all sessions and removes
  the push tokens, marks the panels `DELETED` and removes their
  `tbl_pnl_map` routes.)*
- [x] **Adding a panel is not one transaction.** *(Fixed 14/12/2026,
  `7aa6de1`: `add_panel.php` runs in a transaction and rolls back if the
  route fails.)* If the route
  (`tbl_pnl_map`) fails, the app still says "added" and alerts never arrive;
  two adds at the same moment can get the same number.
- [ ] **Setup script is incomplete.** `001_create_tables.sql` does not cover
  `tbl_fogshield_users` / `tbl_fogshield_device_tokens`; no UNIQUE on mobile.
- [x] **Deleting a panel deletes its whole alert history.** *(Fixed: soft
  delete, status `DELETED`, logs kept. Only a just-added panel with no logs
  is removed for good.)*
- [x] **One phone, two users:** a phone that never logged out gets both users'
  alerts. *(Fixed 14/12/2026: a push token belongs to one user; logging in
  removes it from any other user (`auth.php`). The app also clears the old
  user's filters / vendor / notifications on logout and on 401: `a9c8dd8`.)*
- [ ] **Root `sync_panel_log.php` has no `file_exists()` check.** Shared
  production file: needs sign-off before changing.

## 4. App

- [ ] **Panel share and admin-transfer invites in the bell.** In FireNex the
  bell list shows only these invites (accept / reject). FogShield has no panel
  sharing yet, so this waits for that feature.
- [x] **Bell notifications are kept only on the phone.** *(Fixed 14/12/2026,
  `7aa6de1` / `0b30aae`: `tbl_fogshield_notifications`,
  `get_notifications.php`, `mark_notifications_read.php`; the bell reads the
  server list and falls back to the phone list offline. Phone check
  pending.)* The list (newest 100
  per user) lives on the device, so a new phone or a reinstall starts empty.
  Fix: a server endpoint that returns the user's last 100 alerts, and the bell
  reads from it.
- [x] **iPhone, app closed:** iOS shows the push itself, and it joins the bell
  list only when the user taps it to open the app. *(Same fix as above: the
  server keeps every alert, so it shows in the bell next time. Check on an
  iPhone.)*
- [x] **`edit_panel.dart` is no longer used** (the details page edits in place).
  *(Already gone: no such file in `lib/`.)*
- [x] **Version:** bumped to `2.0.1+17` in `pubspec.yaml` (was `2.0.0+16`) before the next store build.

## 5. Live tests (need real devices)

- [ ] Everything in [LIVE_CHECK_2026-12-14.md](LIVE_CHECK_2026-12-14.md)
  (login, OTP and its limits, signup, logout / switch user, 401, bell,
  force update, SR1 settings, G4 card text, navigation).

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
