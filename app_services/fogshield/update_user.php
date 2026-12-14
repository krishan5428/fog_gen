<?php
// fogshield/update_user.php — stores FCM device token OR updates profile fields.
// Phase 3 hardening:
//   - Changing password requires current_password (verified against DB hash)
//     and revokes all other login sessions for this user.
//   - Mobile updates normalize the number like login and check duplicates
//     across both normalized and raw formats.
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

function fs_update_user_reply($con, bool $status, int $code, string $message, $data = null): void {
    echo json_encode([
        "status"  => $status,
        "code"    => $code,
        "msg"     => $message,
        "message" => $message,
        "data"    => $data,
    ]);
    if ($con) sqlsrv_close($con);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    fs_update_user_reply(null, false, 405, "Invalid request method");
}

$authUser = requireUser($con, true);
$usr_id = (int)$authUser['usr_id'];
$dev_id = trim($_POST['dev_id'] ?? ($_POST['device_id'] ?? ''));

$profileFields = ['name', 'email', 'mobile', 'password'];
$updates = [];
$params  = [];
$changingPassword = false;
$normalizedMobile = null;

foreach ($profileFields as $f) {
    if (!array_key_exists($f, $_POST)) continue;
    $v = trim((string)$_POST[$f]);
    if (in_array($f, ['mobile', 'password'], true) && $v === '') {
        fs_update_user_reply($con, false, 422, "$f cannot be empty");
    }
    if ($f === 'password') {
        $currentPassword = trim((string)($_POST['current_password'] ?? ''));
        if ($currentPassword === '') {
            fs_update_user_reply($con, false, 422, "Current password is required");
        }
        $pwStmt = sqlsrv_query(
            $con,
            "SELECT TOP 1 password FROM tbl_fogshield_users WHERE usr_id = ? AND status = 'ACTIVE'",
            [$usr_id]
        );
        $pwRow = $pwStmt ? sqlsrv_fetch_array($pwStmt, SQLSRV_FETCH_ASSOC) : null;
        if (!$pwRow || !fogshield_password_check($pwRow['password'] ?? null, $currentPassword)) {
            fogshield_audit($con, $usr_id, null, 'change_password', 'failed', ['reason' => 'wrong current password']);
            fs_update_user_reply($con, false, 401, "Current password is incorrect");
        }
        $changingPassword = true;
        $updates[] = "password = CAST(? AS VARCHAR(255))";
        $params[]  = fogshield_password_store($v);
    } elseif ($f === 'mobile') {
        $norm = fogshield_normalize_mobile($v);
        if ($norm === null) {
            fs_update_user_reply($con, false, 422, "Enter a valid mobile number");
        }
        $normalizedMobile = $norm;
        $updates[] = "mobile = ?";
        $params[]  = $norm;
    } else {
        $updates[] = "$f = ?";
        $params[]  = $v;
    }
}

if ($dev_id === '' && empty($updates)) {
    fs_update_user_reply($con, false, 422, "Nothing to update");
}

if ($dev_id !== '') {
    $sessionId = fogshield_current_session_id();
    $saved = $sessionId !== null
        ? fogshield_save_session_device_token($con, $usr_id, $dev_id, $sessionId)
        : fogshield_store_device_token($con, $usr_id, $dev_id);
    if (!$saved) {
        fs_update_user_reply($con, false, 500, "DB error");
    }
}

if (!empty($updates)) {
    if ($normalizedMobile !== null) {
        $rawMobile = trim((string)$_POST['mobile']);
        $dup = $normalizedMobile !== $rawMobile
            ? sqlsrv_query(
                $con,
                "SELECT TOP 1 usr_id FROM tbl_fogshield_users
                 WHERE (mobile = ? OR mobile = ?) AND usr_id <> ? AND status = 'ACTIVE'",
                [$normalizedMobile, $rawMobile, $usr_id]
            )
            : sqlsrv_query(
                $con,
                "SELECT TOP 1 usr_id FROM tbl_fogshield_users
                 WHERE mobile = ? AND usr_id <> ? AND status = 'ACTIVE'",
                [$normalizedMobile, $usr_id]
            );
        if ($dup && sqlsrv_has_rows($dup)) {
            fs_update_user_reply($con, false, 409, "Mobile number already registered");
        }
    }
    $params[] = $usr_id;
    $stmt = sqlsrv_query($con, "UPDATE tbl_fogshield_users SET " . implode(', ', $updates) . " WHERE usr_id = ?", $params);
    if ($stmt === false) {
        fogshield_log('user_update', "ERROR: update failed", ['usr_id' => $usr_id, 'error' => sqlsrv_errors()]);
        fs_update_user_reply($con, false, 500, "DB error");
    }
    if (sqlsrv_rows_affected($stmt) < 1) {
        fs_update_user_reply($con, false, 404, "User not found");
    }
    $changedFields = array_values(array_intersect($profileFields, array_keys($_POST)));
    if ($changingPassword) {
        fogshield_revoke_all_sessions($con, $usr_id, fogshield_current_session_id());
        fogshield_audit($con, $usr_id, null, 'change_password', 'ok');
    } else {
        fogshield_audit($con, $usr_id, null, 'update_profile', 'ok', ['fields' => $changedFields]);
    }
    // Field names only — never log the password value.
    fogshield_log('user_update', "Profile updated", ['usr_id' => $usr_id, 'fields' => $changedFields]);
}

fs_update_user_reply($con, true, 200, !empty($updates) ? "Updated successfully" : "Token registered");
