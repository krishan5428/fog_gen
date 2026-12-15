# FogShield — manual test checklist

Run on a real Android phone **and** a real iPhone before each release, with a **test account** and **test panels** only (never a customer's panel). Mark each line ✅ / ❌ with a note. The automated suite (`flutter test`) covers the logic; this list covers what needs real hardware, networks and SMS.

Tester: ____  Date: ____  App version: ____  Android device: ____  iPhone: ____

## 1. Account, OTP & Update Gate

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 1.1 | Sign up with a new mobile number + email | 6-digit email OTP prompt → enter OTP → auto-logged in to Home (or Add Vendor with "Skip for now") | | |
| 1.1b | Sign up with an already registered mobile number | Rejected before/on submit with clear conflict error (no account takeover) | | |
| 1.2 | Log in, then cold start | Splash plays the whole logo video (~8 s) → Panel list opens; push permission prompt on first run | | |
| 1.3 | Log in with a wrong password (then 5 times) | Uniform error message ("Invalid mobile or password"); 5th failure locks with 429 cooldown | | |
| 1.4 | Forgot password → enter mobile/email → 6-digit OTP → new password | OTP emailed → reset succeeds → login works with new password | | |
| 1.5 | Drawer → Settings → change password / name / email / mobile (enter current password) | Saved; password/mobile change logs out / revokes old session; wrong current password rejected | | |
| 1.5b | Drawer → Settings → Delete account (enter password) | Account deactivated (`STOP`), sessions/tokens revoked, redirected to Login, receives 0 future pushes | | |
| 1.6 | Log out, log in as **another** test user | Only the second user's panels & notifications show, never the first user's | | |
| 1.7 | Kill and reopen the app while logged in | Splash → panel list, no login | | |
| 1.8 | Force-update check (`app_config.php` `min_version` > installed version) | App blocks on Update App screen and store button opens Play Store / App Store link | | |

## 2. Panel list and offline

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 2.1 | Open the list, pull to refresh | All panels; filter by type works | | |
| 2.2 | Airplane mode → reopen the list | Cached panels show | | |
| 2.3 | Airplane mode → add a FogShield panel → "Save Offline" | "Saved Offline."; panel in the list | | |
| 2.4 | Turn network back on → refresh twice quickly | The offline panel appears on the server **once** (check the web/DB) | | |
| 2.5 | Airplane mode → rename a panel → network on → refresh | Name kept, server has the new name | | |
| 2.6 | Airplane mode → delete a panel → network on → refresh | Gone from the server | | |

## 3. FogShield (SR1) panel

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 3.1 | Add panel → FogShield Pro → IP, port, password, SIMs → Save | Connects, reads MAC/version/account no., panel saved | | |
| 3.2 | Add while another app holds the panel | "Already connected" dialog → disconnect → saves | | |
| 3.3 | Static IP set to an address that accepts but doesn't answer, local IP correct → Extended View | Connects through the local IP (after ~4 s) | | |
| 3.4 | Extended View: dashboard | Date/time ticks; arm status, zones, outputs, mains, signal match the panel | | |
| 3.5 | Panel mains code 9, or panel clock at 10:09 | Arm status still correct; zones still update | | |
| 3.6 | Trigger fogger / Alarm reset / Sounder off from the card (IP) | "Successful" | | |
| 3.7 | Same with the panel's IP unreachable (IP-GSM panel) | Offers SMS → sends `< 1234 OUTPUT n ON >` then `OFF` | | |
| 3.8 | Dashboard: automation on/off, pulse, sounder off, sync time | Each acts on the panel; toast matches | | |
| 3.9 | Leave the dashboard | Panel shows the app disconnected | | |
| 3.10 | Stay idle on the dashboard | Inactivity warning, then auto-disconnect | | |

## 4. More settings (SR1)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 4.1 | Panel ID / Local IP / Destination IP: read and update | Values match the panel; update confirmed | | |
| 4.2 | Telephone numbers: read, edit 2 slots, save | Panel holds the new numbers + alert types | | |
| 4.3 | Telephone numbers with the panel offline | "fetch failed" toast; **Save refuses** and the panel's numbers are unchanged | | |
| 4.4 | Leave the telephone screen while it is loading | No error | | |
| 4.5 | Panel ID with the panel unreachable over IP | "Panel not reachable over IP… only be read over IP"; **no SMS offered** | | |

## 5. Panel details

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 5.1 | Edit site name / address / SIM / admin number | Saved on the server | | |
| 5.2 | Delete (IP reachable) | Panel reset over IP, removed from the list | | |
| 5.3 | Delete (IP unreachable) → SMS → "Remove from App?" | Removed from the list | | |

## 6. Logs and vendor

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 6.1 | Logs for a panel | List with event names and times | | |
| 6.2 | Export PDF → open | File saved (Android: Documents/fogshield/logs; iOS: Files → app → fogshield/logs) and opens | | |
| 6.3 | Logs offline | Last cached logs | | |
| 6.4 | Vendor: add, view, delete | Works; vendor profile shows the data | | |

## 7. Push notifications & server bell inbox

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 7.1 | Trigger an alarm on a test panel, app in foreground | Toast with site / event / time ("Trigger Fogger" / "Fogger triggered", never "Evacuate"); unread badge increments | | |
| 7.2 | Trigger an alarm with app in background and **completely killed** | System notification shown; tapping notification routes directly to that panel's logs (or notifications list) | | |
| 7.3 | Open Bell (`NotificationsScreen`) & mark read / reinstall app | Server notifications load across devices/reinstalls; unread badge clears on mark-read | | |
| 7.4 | Add / edit / delete a panel on Phone A while Phone B is open on the same account | Silent `hub_changed` push refreshes Phone B's panel list automatically | | |
| 7.5 | Server ops check (`GET .../health.php` & `app_config.php`) | `health.php` returns 200 `{status:true, data:{db:true, retention_days:14}}`; `web.config` returns 404 on `logs/`, `sql/`, `4gcom_events.xml` | | |

## 8. G4 (4G / MQTT) devices

Full flow and expected commands: [G4_MQTT_FLOW.md](G4_MQTT_FLOW.md).

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 8.1 | Add Panel → 4G (MQTT) DEVICES → F04L G4; scan the IMEI | "Device Added Successfully"; Device ID, admin no. and destination read back | | |
| 8.2 | Same with a wrong password | "Device MQTT handshake failed"; nothing saved | | |
| 8.3 | Card: Trigger Fogger / Alarm Reset / Sounder Off | "Sent" (confirm dialog does not say "SEND SMS"); output ON then OFF ~9 s later; one push | | |
| 8.4 | Card command with the device offline | After ~8 s, SMS offer | | |
| 8.5 | CONNECT → dashboard, pull to refresh, each command, background > 30 s and back, Back | Live status; reconnects; "Device Disconnected" | | |
| 8.6 | Settings: Device ID, Destination IP, Telephone, Zone Mappings, Audio | Each reads/writes the device | | |
| 8.7 | Device details: change admin number | Device updated first, then the server | | |

## Sign-off

All lines ✅ on both phones, or each ❌ has a ticket: ____ / ____ / ____
