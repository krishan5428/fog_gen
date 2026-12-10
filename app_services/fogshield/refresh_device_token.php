<?php
// fogshield/refresh_device_token.php — register or refresh this phone's FCM
// push token under the authenticated session.
// Fields: device_token, platform (android|ios, optional), old_token (optional).
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method"]);
    exit;
}

$authUser = requireUser($con, true);
$usrId    = (int)$authUser['usr_id'];
$token    = trim((string)($_POST['device_token'] ?? ($_POST['dev_id'] ?? '')));
$platform = trim((string)($_POST['platform'] ?? ($_POST['os'] ?? '')));
$oldToken = trim((string)($_POST['old_token'] ?? ''));

if ($token === '' || strlen($token) < 20 || strlen($token) > 512) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "A valid device_token is required"]);
    sqlsrv_close($con);
    exit;
}

$saved = fogshield_save_session_device_token(
    $con,
    $usrId,
    $token,
    fogshield_current_session_id(),
    $platform !== '' ? $platform : null,
    $oldToken !== '' ? $oldToken : null,
    false
);

if (!$saved) {
    fogshield_log('refresh_token', "Token rejected or held by another live session", ['usr_id' => $usrId]);
    echo json_encode(["status" => false, "code" => 409, "msg" => "Could not register device token"]);
    sqlsrv_close($con);
    exit;
}

fogshield_log('refresh_token', "Device token registered", ['usr_id' => $usrId]);
echo json_encode(["status" => true, "code" => 200, "msg" => "Device registered for notifications", "data" => null]);
sqlsrv_close($con);
