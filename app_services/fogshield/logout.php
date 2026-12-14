<?php
// fogshield/logout.php — revoke the current session and optionally remove this
// phone's FCM device token. Strict Bearer JWT required (Phase 4.1).
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method", "data" => null]);
    exit;
}

$authUser     = requireUser($con, true);
$device_token = trim((string)($_POST['device_token'] ?? ($_POST['dev_id'] ?? '')));
$user_id      = (int)$authUser['usr_id'];
$session_id   = fogshield_current_session_id();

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
echo json_encode(["status" => true, "code" => 200, "msg" => "Logged out successfully", "data" => null]);
sqlsrv_close($con);
