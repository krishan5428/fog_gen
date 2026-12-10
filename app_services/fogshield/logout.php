<?php
// fogshield/logout.php — revoke the current session and optionally remove this
// phone's FCM device token. Supports transitional dual-auth (Bearer preferred;
// legacy user_id + device_token fallback until Phase 4).
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method"]);
    exit;
}

$authUser     = requireUser($con, false);
$device_token = trim((string)($_POST['device_token'] ?? ($_POST['dev_id'] ?? '')));

if ($authUser !== null) {
    $user_id    = (int)$authUser['usr_id'];
    $session_id = fogshield_current_session_id();
    fogshield_log('logout', "Logout attempt (session)", ['user_id' => $user_id, 'session_id' => $session_id]);

    if ($session_id !== null && $session_id > 0) {
        fogshield_revoke_session($con, $session_id);
    }
    if ($device_token !== '') {
        sqlsrv_query(
            $con,
            "DELETE FROM tbl_fogshield_device_tokens WHERE user_id = ? AND device_token = ?",
            [$user_id, $device_token]
        );
    }
    fogshield_audit($con, $user_id, null, 'logout', 'ok');
    fogshield_log('logout', "Logout successful", ['user_id' => $user_id]);
    echo json_encode(["status" => true, "code" => 200, "msg" => "Logged out successfully"]);
    sqlsrv_close($con);
    exit;
}

// Legacy fallback for pre-Phase 2 app versions without Bearer auth
$user_id = trim((string)($_POST['user_id'] ?? ($_POST['usr_id'] ?? '')));
if ($user_id === '' || $device_token === '') {
    echo json_encode(["status" => false, "code" => 422, "msg" => "user_id and device_token are required"]);
    sqlsrv_close($con);
    exit;
}
if (!ctype_digit($user_id)) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Invalid user_id"]);
    sqlsrv_close($con);
    exit;
}

fogshield_log('logout', "Logout attempt (legacy)", ['user_id' => $user_id]);
$stmt = sqlsrv_query(
    $con,
    "DELETE FROM tbl_fogshield_device_tokens WHERE user_id = ? AND device_token = ?",
    [(int)$user_id, $device_token]
);

if ($stmt) {
    $rows = sqlsrv_rows_affected($stmt);
    fogshield_log('logout', $rows > 0 ? "Logout successful — device token removed" : "Logout — token not found (already removed)", ['user_id' => $user_id]);
    echo json_encode(["status" => true, "code" => 200, "msg" => $rows > 0 ? "Logged out successfully" : "Logged out (token already removed)"]);
} else {
    fogshield_log('logout', "Logout failed — DB error", ['user_id' => $user_id, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Logout failed"]);
}
sqlsrv_close($con);
