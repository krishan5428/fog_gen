# Changelog

All notable changes to the FogShield app. Newest first. Dates are commit dates.

## 2.0.1 — 2026-12-14

### Added
- Email OTP verification for sign-up (`signup_email_code.php`) and password reset (`reset_password.php`), with automatic JWT sign-in on sign-up.
- Force-update gate (`app_config.php`, `AppUpdateChecker`, `UpdateAppScreen`) and non-blocking cold start (`<= 2s` splash preload).
- Server-backed Notifications Bell inbox (`tbl_fogshield_notifications`, `get_notifications.php`, `mark_notifications_read.php`) synced across foreground, background, killed state, and reinstalls, plus silent `hub_changed` pushes on panel changes.
- Pending notification tap queue (`PushTap`) so tapping an alert push on cold start or resume opens that panel's event history.
- Operational health endpoint (`health.php`) and 14-day automatic log retention (`log_helper.php`).

### Security & Auth
- Real HS256 session JWTs (`auth.php`, `tbl_fogshield_sessions`), bcrypt password hashing, per-account and per-IP login lockout (`429`), and strict Bearer authentication across all endpoints.
- Secure token/user persistence via `FlutterSecureStorage`, automatic `401` session expiry logout, redacted API logging, and zero plaintext password storage on the device.
- Atomic panel creation (`sp_getapplock` + transaction rollback in `add_panel.php`), preserved event logs on panel soft-delete, and full token/panel/session cleanup on account deletion (`del_user.php`).

### Fixed & Changed
- Migrated top-level app navigation to `go_router` with central auth/update route guards and removed legacy `CustomNavigation`.
- Hardened `ScreenUtilInit` tablet clamping (`500px` max frame, `0.9–1.15` text scale clamp) and wired `AppTheme.lightTheme` to `AppPalette` & `AppText` design tokens.
- Fixed SR1 `"FLUID: LOW"` indicator check (`"ARM ALERT"`) and removed misleading `"SEND SMS"` confirmation text on G4/IP panel cards.
- Updated panel card actions, drawer, floating `CustomAppBar`, and theme styling for FogShield UI parity.

## 2.0.0 — 2026-11-30

Major release: FogShield now uses its own backend (sign up again; an old saved login is cleared), G4 (4G MQTT) devices, and adding panels by price-list model.

### Added
- G4 (4G) devices over MQTT, imported from FireNex: add device with on-device checks and rollback, panel card quick actions (Alarm Reset / Trigger Fogger / Sounder Off) with SMS fallback, dashboard, settings (Device ID, Destination IP, Telephone, Zone Mappings, Audio), device details. See `docs/G4_MQTT_FLOW.md`, `docs/PLAN_G4_IMPORT.md`.
- Test suite (unit, view-model, screen smoke tests) and a manual test checklist.
- README.

### Changed
- Heartbeat events (HBT999, sent by a device every ~2 minutes) no longer reach the app: no push notification and not shown in the event history. They are still written to the global log and forwarded to AMS. Existing database rows are not changed; the history API leaves them out.
- Panel card: both IP and G4 cards show ALARM RESET | TRIGGER FOGGER, then SOUNDER OFF | CONNECT (IP: CONNECT opens the control screen, was EXTENDED VIEW).
- Add panel: each model card shows the model code, its size below, an IP or 4G icon, and the arrow centred.
- IP panel details page now looks like the G4 details page: fields edited in place and saved with UPDATE DEVICE (same keys as the old EDIT screen); site address and admin number keep their panel-writing flows (edit buttons); MORE SETTINGS and DELETE DEVICE below.
- "Evacuate/Evacuation" is called "Trigger Fogger" everywhere: G4 dashboard, toasts, G4 alert names (`4gcom_events.xml`: "Fogger triggered"). The server also renames an "Evacuation" event name sent by a panel (SR1 push, FogShield log, history API); AMS still gets the panel's raw data.
- G4 (MG4) panel card uses FogShield names: TRIGGER FOGGER (was EVACUATE) and SOUNDER OFF (was SILENCE), same commands as before. The trigger confirmation now says "Trigger Fogger" on every card. The G4 dashboard (CONNECT) is unchanged (FireNex screen).
- G4 add: the app now reads the Device ID, admin number and destination back up to 3 times (3 s apart) before failing, because some devices apply the write a few seconds late. A failed add is removed for good (`delete_panel.php` `permanent=1`, only for a row under 10 minutes old with no alerts), so no `DELETED` row is left behind. A user's own delete still keeps the row (soft delete).
- Add panel follows the Jan 2026 price list: pick FogShield Pro or Nexus, then the model (size, MG4I or MG4). MG4I (IP + GSM) opens the IP form; MG4 (4G) opens the G4 (MQTT) form. The panel is saved as e.g. "FogShield Pro 4590 cu ft (MG4I)" with its model code in `pnl_model`. "FogShield Edge" (never a real product) and the FireNex G4 fire panels are no longer offered; panels already added are unchanged. Server: run `sql/004_panel_model.sql` before uploading `add_panel.php`.
- G4 "Add device" and "Device details" screens are now the FireNex files as they are (only import paths differ). The user model carries FireNex's `role` (default `customer`; FogShield's login sends none), so every FogShield user still sees "Delete device".

### Changed (backend)
- The app now talks only to FogShield's own backend folder `app_services/fogshield/` (panels, logs, users, vendors), built like FireNex, with its own tables (`tbl_panel_fogshield`, `tbl_fogshield_users`, …). Fresh start: accounts made on the old shared backend are not carried over — sign up again.
- The backend code `app_services/fogshield/` and its tests `app_services/fogshield_tests/` are now in this repo, so the server is deployed from committed code. The rest of `app_services/` and `common/` stay out of git.
- Every backend credential (AMS auth, mailer password, G4 secret) moved out of the code into `fogshield/config.php`, which is not in git; `config.example.php` is the template. A direct G4 call is refused when no secret is set, and forgot password returns an error when no mailer is set.
- Backend logs are private: `fogshield/web.config` turns off folder listing and hides `logs/`, `sql/` and `4gcom_events.xml` from the web (they were all browsable). The G4 log masks the shared secret (`"secret":"***"`) instead of writing it.
- New logs: forgot password (`logs/forgot_password/`: mobile and outcome, never the password) and vendor lookup errors (`logs/vendor_get/`).

### Fixed
- Android: alert pushes never appeared while the app was in the background or closed. The backend sends Android pushes as data-only, and the app didn't show them itself; it now puts them in the notification tray (as FireNex does). The in-app alert toast shows the server's text (G4 alerts used to show "Event: N/A").
- A login saved by an older app version is no longer trusted after the move to the FogShield backend: it is cleared on start (user logs in again), so an old user id can never read another user's panels.
- Login failure now shows the server's reason ("User not registered", "Invalid mobile or password") instead of "Something went wrong!".
- A panel update or delete rejected by the server was shown as "Updated/Deleted Offline" and queued, because a reply with a missing or differently named key crashed the parser.
- A panel added offline could be sent to the server twice when two list refreshes ran at once.
- Logout left the previous user's profile, password, panel list and offline queue on the phone; the next user saw the old panels and the old user's offline changes were sent under the new account.
- SR1 connection never fell back to the local IP when the static IP connected but did not answer.
- SR1 dashboard showed the wrong ARMED/DISARMED state and stopped updating zones when the mains code was 9 or the panel clock read 10:09.
- Telephone numbers: a failed read showed 10 blank slots and Save then wiped all numbers on the panel; Save is now refused until a full read succeeds.
- Telephone numbers: leaving the screen during the read raised an error.
- More Settings → Panel ID: when the panel was not reachable over IP, the app offered an SMS that sent the text "message" and then said "Address updated successfully". The SMS option is removed; the app now says the Panel ID can only be read over IP.
- The login response (user data and token) was written to the device log in release builds.

### Security
- The login password is now kept in secure storage (Keychain / Android Keystore) instead of plain SharedPreferences; an existing plain copy is moved on first read.

### Changed
- Android build: Gradle 8.14, Android Gradle Plugin 8.11.1, Kotlin 2.2.20 (required by the current Flutter SDK).
- Deprecated Flutter APIs replaced (`withOpacity`, `WillPopScope`, `Table.fromTextArray`, toast close button).

## 1.1.0 — 2026-02-06
- Published version 1.1.0: push notifications on Android and iOS, panel logs, bug fixes.

## Earlier
- 2026-01-13 — Local setup of remote panel data.
- 2026-01-06 — Sounder off and reconnection.
- 2025-12-09 — App integrated with the backend API.
- 2025-10-30 — Last version on the local database.
- 2025-10-18 — IP panel updates.
- 2025-09-24 — Initial version.
