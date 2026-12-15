# Live check: 14 Dec 2026 changes

Things to check on a real phone after the 14/12 server deploy and before the app release. Use a **test account** and **test panels** only, never a customer's panel.

For each line, mark ✅ or ❌ and add a note. If something fails, send a screenshot.

The full release checklist is still [MANUAL_TEST_CHECKLIST.md](MANUAL_TEST_CHECKLIST.md). This file only covers what changed today.

Tester: ____  Date: ____  App version: ____  Android: ____  iPhone: ____

## 0. Server (already done)

| # | Check | Result |
|---|---|---|
| 0.1 | SQL 006 + 007 ran, with 10 + 12 columns and 4 indexes | ✅ 14/12 |
| 0.2 | All 27 PHP files are on the server | ✅ 14/12 |
| 0.3 | `health.php` shows `db: true`, `logs_writable: true` and `jwt_configured: true` | ✅ 14/12 |
| 0.4 | `get_panels.php` with no token returns 401 "Please log in" | ✅ 14/12 |

## 1. Login

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 1.1 | Log in with the right password | Panel list opens. No "Server configuration error" | | |
| 1.2 | Log in with a wrong password | "Invalid mobile or password" | | |
| 1.3 | Kill the app and open it again | Goes straight to the panel list, no login screen | | |
| 1.4 | Watch the splash | The whole logo video plays (~8 s), then the app moves on | | |

## 2. Forgot password (OTP)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 2.1 | Forgot password, then enter your mobile | "Verification code sent to a***@…", and a 6-digit code arrives by email. This also shows SMTP works | | |
| 2.2 | Ask for a code again **right away** | "Please wait a minute before asking for another code." No new mail | | |
| 2.3 | Wait 1 minute and ask again | New code arrives. The old code no longer works | | |
| 2.4 | Ask 5 times in one hour, waiting 1 minute between each, then ask a 6th time | 6th request: "Too many codes requested. Please try again in an hour." | | |
| 2.5 | Enter the right code with a 5-character password | "Password must be at least 6 characters." The code still works afterwards | | |
| 2.6 | Enter a wrong code | "Invalid verification code." | | |
| 2.7 | Enter a wrong code 5 times | "Too many wrong codes. Please request a new one." | | |
| 2.8 | Enter the right code with a new password of 6+ characters | "Password reset successfully". Logging in with the **new** password works and the old one fails | | |
| 2.9 | Forgot password using your **email** instead of mobile | Works the same as 2.1 | | |
| 2.10 | Forgot password with an unknown mobile | "User not found" | | |

## 3. Signup (OTP)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 3.1 | Sign up with a new mobile and email | 6-digit code arrives by email. After entering it, the account is created and you are logged in | | |
| 3.2 | Ask for the signup code again right away | "Please wait a minute…" | | |
| 3.3 | Sign up with a mobile that is already registered | "Mobile number is already registered. Please log in." | | |
| 3.4 | Enter a wrong signup code | Rejected, and no account is created | | |

## 4. Account changes (Settings)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 4.1 | Settings → change password | "Updated Successfully", then the Login screen opens. The new password works | | |
| 4.2 | Settings → change name / email / mobile (one at a time) | Saved, then the Login screen opens | | |
| 4.3 | After 4.1, press the back button on the Login screen | The app closes. It does not go back into Home | | |
| 4.4 | Settings → Log out | Login screen. Back button does not return to Home | | |

## 5. Logout and switching user (fixed today)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 5.1 | User A: set a site filter and a panel-type filter, then open notifications | Filters applied | | |
| 5.2 | Log out, then log in as user B on the same phone | Filters are back to **All**. Only B's panels, vendor and notifications show | | |
| 5.3 | Log out of B, then log in as A again | Only A's data shows | | |

## 6. Token expiry (401) (fixed today)

How to force it: on the server, run `UPDATE tbl_fogshield_sessions SET revoked = 1 WHERE usr_id = <test user id>`.

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 6.1 | With the app open, run the SQL above, then pull to refresh the panel list | The Login screen opens by itself | | |
| 6.2 | Log in again (same or another user) | Fresh data. Nothing left over from before | | |
| 6.3 | Kill the app and reopen it after 6.1 | The Login screen shows, not Home | | |

## 7. Notifications inbox

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 7.1 | Trigger an alarm on a test panel | Push arrives. The bell shows an unread count | | |
| 7.2 | Open the bell inbox | The alarm is in the list with site name and time | | |
| 7.3 | Mark it as read or clear all | The unread count goes down or to 0, and stays that way after an app restart | | |
| 7.4 | Tap the push while the app is closed | The app opens on the right screen | | |

## 8. Force update

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 8.1 | In the server `config.php`, set `min_version` higher than the installed app (for example `9.0.0`) and open the app | "Update App" screen. The button opens the store | | |
| 8.2 | Put `min_version` back to `1.0.0` | The app opens normally | | |

## 9. SR1 settings screens (socket fix)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 9.1 | SR1 panel → More settings → Panel ID | Panel ID is read and shown | | |
| 9.2 | More settings → Local IP / Destination IP | Read, edit and save all work | | |
| 9.3 | Telephone numbers → read, change one number, then save | All 10 slots are written, then re-read, and the new number shows | | |
| 9.4 | Press Save twice quickly | No error. Values are saved once and are correct | | |

## 10. SR1 dashboard

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 10.1 | Fluid input in **ARM ALERT** | "FLUID LOW" shows | | |
| 10.2 | Fluid input normal or in ALARM | "FLUID LOW" does **not** show | | |
| 10.3 | Fogger / Reset / Sounder buttons on the Control page | Work as before. No change was made to SR1 output mapping | | |
| 10.4 | Home card buttons on an SR1 panel | Work as before (AUTO 1–3) | | |

## 11. G4 panel

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 11.1 | Home card → Alarm Reset / Sounder Off on a G4 panel | Confirm text says "Are you sure you want to reset the alarm?". It must **not** say "SEND SMS" | | |
| 11.2 | Same on an SMS-only panel | The confirm text still says "SEND SMS" | | |
| 11.3 | G4 dashboard | Signal bars, mains, 4 zones, and the Alarm Reset / Trigger Fogger buttons all work | | |

## 12. Navigation (go_router)

| # | Do | Expected | Android | iOS |
|---|---|---|---|---|
| 12.1 | On Home, press the back button | The app closes | | |
| 12.2 | Home → panel → settings → back, back, back | Returns step by step to Home | | |
| 12.3 | Tap a push notification while the app is open | Opens the right panel or screen | | |

## Still open (no change made, ask the hardware team)

- G4: what each output (081 / 082 / 083) really does on the MG4 panel.
- G4: should the app turn disabled outputs back on by itself?
- G4: the SMS fallback has no 9 s gap between ON and OFF.
