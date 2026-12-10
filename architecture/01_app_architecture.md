# 01. App Architecture (FogShield / `fog_gen`, Flutter)

How the mobile app is currently built: its layers, where state lives, how it talks to panels and the backend, and the planned migration path toward the `securico_x` standard.  
Baseline established during **Phase 1**.

Related: [02 lifecycle](02_app_lifecycle.md) · [pending tasks](../docs/PENDING_TASKS.md)

---

## 1. What the app is

A customer & installer app for the **FogShield** product range (**FogShield Pro** and **FogShield Nexus**), supporting two hardware generations under one dashboard:

- **SR1 IP / IP+GSM / GSM panels** (`MG4I` models) — controlled over direct TCP sockets (`SocketRepository`) or SMS fallback (`send_sms.dart`), with events logged via `TCPSocketListener.cs` → `sync_panel_log.php`.
- **G4 / 4GCOM MQTT panels** (`MG4` models, `pnl_type = '4GCOM'`) — controlled over TLS MQTT (`mqtt_client`, mTLS client certs fetched via `CertificateStore`), with alerts pushed via `mqtt_4gcom_alert.php`.

A user can:

- sign up, log in, and register a vendor/installer profile;
- add Pro / Nexus panels by `MG4I` (IP) or `MG4` (4G/MQTT) model selection and QR IMEI scan;
- arm, trigger fogger, reset alarm, silence sounder, and inspect live panel/zone/output status;
- view & export PDF panel logs, configure telephone alert numbers, IP/destination settings, and G4 audio voice slots;
- receive FCM push alerts (stored locally in `AlertInbox` per user, up to 100 entries).

## 2. Tech stack (Current Baseline vs Target)

| Concern | Current (`fog_gen` Phase 1) | Planned Target (`securico_x` Parity) |
|---|---|---|
| Framework | Flutter (Android + iOS, SDK `^3.9.2`) | Flutter (same) |
| State | Mixed: `flutter_bloc` (`Cubit`) + `provider` (`ChangeNotifier`) + local `setState` | Unified `flutter_riverpod` (Phase 6) |
| Routing | Imperative `CustomNavigation` (`Navigator 1.0`) | Declarative `go_router` with auth & onboarding guards (Phase 5) |
| HTTP | `Dio` via `ApiClient` (10s timeouts, no auth/redacting interceptors yet) | Hardened `ApiClient` with Bearer JWT, `401` handler & redacted logging (Phase 2) |
| Panel Transport | SR1: `SocketRepository` TCP + SMS; G4: `FourGMqttService` (`mqtt_client` mTLS) | Preserved untouched behind injected repos (Phase 6) |
| Push | `firebase_messaging` + `flutter_local_notifications` + local `AlertInbox` | Unified `NotificationManager` + server-backed notifications (Phase 4) |
| Storage | `shared_preferences` (session, flags, offline panel queue, `AlertInbox`), `flutter_secure_storage` (MQTT certs) | `flutter_secure_storage` for JWT & user data; zero plaintext passwords on device (Phases 2–3) |
| Layout | `flutter_screenutil` (360×800), bundled `Montserrat` font, `toastification` | Hardened `ScreenUtilInit` (`RebuildFactors.orientation`), design tokens (Phase 7) |

## 3. Layers

```
┌──────────────────────────────────────────────────────────────────────┐
│ presentation/ & features/                                            │
│   screens/<feature>/   UI widgets + ChangeNotifier ViewModels        │
│   cubit/               PanelCubit, UserCubit, VendorCubit,           │
│                        SiteCubit, PanelSimNumberCubit, ForgotPass    │
│   bottom_sheet_dialog/ · dialog/ · widgets/                          │
├──────────────────────────────────────────────────────────────────────┤
│ core/repo/ & core/data/repo_impl/ & features/mqtt/repository/        │
│   UserRepo · PanelRepo · VendorRepo · LogsService                    │
│   SocketRepository (SR1 TCP) · MqttRepository / FourGRepository (G4) │
├──────────────────────────────────────────────────────────────────────┤
│ core/api/                                                            │
│   ApiClient (Dio singleton) · WebUrlConstants (fogshield/*.php)      │
├──────────────────────────────────────────────────────────────────────┤
│ core/mqtt/ (CertificateStore) · core/notifications/ (AlertInbox)     │
│ core/utils/ (Packets, SecureStorageHelper, ToastHelper) · utils/     │
└──────────────────────────────────────────────────────────────────────┘
```

**Transport boundaries:**

- **Backend REST API (`WebUrlConstants.baseUrl`):** `https://securicoconnect.com/cms/apps/Securico/app_services/fogshield/*.php`, plus `mqtt_certificates/get_mqtt_certificates.php` for G4 TLS certificates.
- **SR1 Hardware Control:** Direct TCP socket (`Packets` → `SocketRepository`) with SMS fallback (`send_sms.dart`) when offline or on GSM-only panels.
- **G4 Hardware Control:** Mutual-TLS MQTT via `MqttRepository` / `FourGMqttService` + audio file HTTP helper (`http://devicecloudlink.com:6001/...`).

## 4. State & Offline Support (Current)

- **`PanelCubit` (`lib/presentation/cubit/panel/panel_cubit.dart`):** Fetches panels (`get_panels.php`), caches them per user in `SharedPreferences` (`cached_panels_<userId>`), and maintains an offline mutation queue (`pending_adds_`, `pending_updates_`, `pending_deletes_`) synced on reconnect via `PanelSyncService`. Also updates `SiteCubit` and `PanelSimNumberCubit` for duplicate checks.
- **`UserCubit` & `VendorCubit`:** Handle login, signup, profile updates, account deletion, and vendor CRUD.
- **`MqttControlScreen` & `MainScreen`:** Direct hardware control dashboards for G4 (MQTT) and SR1 (TCP/SMS) panels respectively.

## 5. Navigation (Current)

`CustomNavigation.instance` (`lib/utils/navigation.dart`) wraps `Navigator.push`, `pushReplacement`, and `pushAndRemoveUntil`:

- `SplashScreen` (6s logo video) → `PanelListPage` (if `is_logged_in`) or `LoginScreen`.
- `LoginScreen` → `AddVendorPage` (if `!vendorAdded`) or `PanelListPage`.
- `PanelListPage` opens `PanelTypeDialog` (FogShield Pro / Nexus model picker → `AddPanelFormScreen` for `MG4I` or `AddMqttPanelPage` for `MG4`), `MainScreen` (SR1 control), `MqttControlScreen` (G4 control), `PanelDetailsScreen` / `MqttPanelDetailsScreen`, `NotificationsScreen`, `ProfilePage`, `VendorProfilePage`, and `LogsScreen`.

## 6. PHP Backend (`app_services/fogshield/`)

Dedicated per-app backend isolated from `firenex` and `connect`, sharing SQL Server (`common/db.php`), FCM (`common/fcm.php`), and root routing tables (`tbl_pnl_map` for SR1 `sync_panel_log.php` and G4 `mqtt_4gcom_alert.php`):

- Endpoints: `login.php`, `signup.php`, `forgot_password.php`, `update_user.php`, `del_user.php`, `get_panels.php`, `add_panel.php`, `update_panel.php`, `delete_panel.php`, `fetch_logs.php`, `add_vendor.php`, `get_vendors.php`, `del_vendor.php`, `sync_panel_log.php`.
- Automated PHP regression suites in `app_services/fogshield_tests/` (`run_tests.php` and `run_handler_tests.php`).
