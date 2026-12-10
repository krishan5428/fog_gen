# 02. App Lifecycle (FogShield / `fog_gen`, Flutter)

What happens, in order, from cold start through login, hardware control, push alerts, and logout.  
Baseline established during **Phase 1**.

Related: [01 app architecture](01_app_architecture.md) · [pending tasks](../docs/PENDING_TASKS.md)

---

## 1. Cold start (`lib/main.dart` → `FogShieldApp` → `SplashScreen`)

```
main()
 ├─ WidgetsFlutterBinding.ensureInitialized()
 ├─ await Firebase.initializeApp()              ── (to be unawaited in Phase 4)
 ├─ await AppInfo.instance.init()
 ├─ FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler)
 ├─ await flutterLocalNotificationsPlugin.initialize(...)  (Android channel + Darwin)
 ├─ unawaited(CertificateStore.instance.initialize())      (G4 mTLS certs in background)
 └─ runApp(FogShieldApp)
        │
        ▼
FogShieldApp (MultiRepositoryProvider + MultiBlocProvider + ScreenUtilInit)
 ├─ _setupInteractedMessage()                 ── getInitialMessage / onMessageOpenedApp
 ├─ _setupForegroundToast()                   ── FirebaseMessaging.onMessage → AlertInbox + Toast
 └─ home: SplashScreen
        │
        ▼
SplashScreen (6 s logo_video.mp4)
 ├─ if is_logged_in == true:
 │    ├─ _syncTokenInBackground()             ── updates device_id via UserCubit if token changed
 │    └─ CustomNavigation.pushReplace → PanelListPage
 └─ else:
      └─ CustomNavigation.pushReplace → LoginScreen
```

## 2. Login, Signup & Onboarding

```
LoginScreen
 ├─ Request notification permission → fetch FCM token
 └─ UserCubit.login(mobile, pass, fcmToken) → POST fogshield/login.php
       ├─ success:
       │    ├─ save login state, user_id, user_data, device_type in SharedPreferences
       │    │  (Phase 2 moves token + user_data to FlutterSecureStorage; Phase 3 removes stored password)
       │    ├─ if !vendorAdded → AddVendorPage
       │    └─ else → fetch VendorRepoImpl.getVendor → PanelListPage
       └─ failure → SnackBar with server message
```

## 3. Panel List & Hardware Control

```
PanelListPage
 ├─ PanelListViewModel.initialLoad → PanelCubit.getPanel(userId)
 │    ├─ emits cached panels immediately if available
 │    ├─ syncs offline pending_adds / pending_updates / pending_deletes queue
 │    └─ fetches fogshield/get_panels.php → updates cache + SiteCubit + PanelSimNumberCubit
 │
 ├─ SR1 Panel (MG4I):
 │    ├─ MainScreen / PanelCard → SocketRepository.sendPacketSR1(...) over TCP
 │    └─ Fallback to SMS (send_sms.dart) for GSM / offline panels
 │
 └─ G4 Panel (MG4 / pnl_type == '4GCOM'):
      ├─ CertificateStore ensures mTLS client cert + key + CA ready
      └─ FourGMqttService / MqttRepository connects via TLS MQTT and exchanges commands/telemetry
```

## 4. Push Notifications & Alert Inbox

```
Panel Event ─► TCPSocketListener / MQTT Bridge
                 ├─ SR1: root app_services/sync_panel_log.php → tbl_pnl_map → fogshield/sync_panel_log.php
                 └─ G4:  root app_services/mqtt_4gcom_alert.php → tbl_pnl_map → fogshield FCM send
                       │
                       ▼
                 Device receives FCM
                  ├─ Foreground: FogShieldApp listener → AlertInbox.saveFromPush() + Toastification banner
                  ├─ Background / Killed: _firebaseMessagingBackgroundHandler
                  │    └─ PushNotification.showOnAndroid() + AlertInbox.saveFromPush()
                  └─ Bell icon / NotificationsScreen reads per-user AlertInbox from SharedPreferences
                       (Phase 4 migrates to server-backed tbl_fogshield_notifications)
```

## 5. Logout & Account Deletion

```
Logout (ProfilePage / VendorProfilePage / AppDrawer)
 ├─ PanelCubit.resetState()
 ├─ SharedPreferenceHelper.clearLoginState() (clears session, keeps cached panels/queue safe per user key)
 └─ CustomNavigation.pushAndRemove → LoginScreen
    (Phase 2 wires logout.php token revocation + Bearer JWT invalidation)

Account Deletion (ProfilePage)
 └─ UserCubit.deleteUser → POST fogshield/del_user.php → clearLoginState → LoginScreen
    (Phase 3 adds password verification, device token cleanup, and panel soft-delete)
```
