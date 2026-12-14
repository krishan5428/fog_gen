<?php
// fogshield/login.php — authenticate against tbl_fogshield_users, verify
// password (bcrypt/argon or transparent re-hash of legacy plaintext), enforce
// 5-attempt / 15-min lockout (code 429), create tbl_fogshield_sessions row,
// bind FCM token to the session, and issue an HS256 JWT.
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method", "data" => null]);
    exit;
}

$rawMobile = trim((string)($_POST['mobile'] ?? ($_POST['login_id'] ?? '')));
$pass      = trim((string)($_POST['pass']   ?? ($_POST['password'] ?? '')));
$dev_id    = trim((string)($_POST['dev_id'] ?? ($_POST['device_token'] ?? ($_POST['device_id'] ?? ''))));
$dev_info  = trim((string)($_POST['dev_info'] ?? ''));
$platform  = trim((string)($_POST['platform'] ?? ($_POST['os'] ?? '')));

if ($rawMobile === '' || $pass === '') {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Mobile and password are required", "data" => null]);
    sqlsrv_close($con);
    exit;
}

$mobile = fogshield_normalize_mobile($rawMobile) ?? $rawMobile;
$clientIp = fogshield_client_ip();

$ipLockSeconds = fogshield_ip_login_lock_seconds($con, $clientIp);
if ($ipLockSeconds > 0) {
    $minutes = max(1, (int)ceil($ipLockSeconds / 60));
    fogshield_audit($con, null, null, 'login', 'denied', ['reason' => 'ip_rate_limit', 'mobile' => $mobile]);
    fogshield_log('login', "Login rate-limited by IP", ['ip' => $clientIp, 'minutes' => $minutes]);
    echo json_encode([
        "status" => false,
        "code"   => 429,
        "msg"    => "Too many failed login attempts. Try again in $minutes minute(s).",
        "data"   => null,
    ]);
    sqlsrv_close($con);
    exit;
}

fogshield_log('login', "Login attempt", ['mobile' => $mobile]);

if ($mobile !== $rawMobile) {
    $stmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, name, email, mobile, password, status, dev_info, enrolled_on, c_on, vendor_name, failed_logins, locked_until
         FROM tbl_fogshield_users
         WHERE mobile = ? OR mobile = ?
         ORDER BY CASE WHEN mobile = ? THEN 0 ELSE 1 END",
        [$mobile, $rawMobile, $mobile]
    );
} else {
    $stmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, name, email, mobile, password, status, dev_info, enrolled_on, c_on, vendor_name, failed_logins, locked_until
         FROM tbl_fogshield_users
         WHERE mobile = ?",
        [$mobile]
    );
}

$user = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;

if (!$user) {
    fogshield_audit($con, null, null, 'login', 'failed', ['reason' => 'not registered', 'mobile' => $mobile]);
    fogshield_log('login', "Login failed - user not registered", ['mobile' => $mobile]);
    echo json_encode(["status" => false, "code" => 401, "msg" => "Invalid mobile or password", "data" => null]);
    sqlsrv_close($con);
    exit;
}

$user_id = (int)$user['usr_id'];
if (strtoupper(trim((string)($user['status'] ?? ''))) !== 'ACTIVE') {
    fogshield_audit($con, $user_id, null, 'login', 'denied', ['reason' => 'inactive']);
    fogshield_log('login', "Login failed - inactive account", ['usr_id' => $user_id]);
    echo json_encode(["status" => false, "code" => 401, "msg" => "Invalid mobile or password", "data" => null]);
    sqlsrv_close($con);
    exit;
}

$lockSeconds = fogshield_login_lock_seconds($user);
if ($lockSeconds > 0) {
    $minutes = max(1, (int)ceil($lockSeconds / 60));
    fogshield_audit($con, $user_id, null, 'login', 'denied', ['reason' => 'locked']);
    fogshield_log('login', "Login locked", ['usr_id' => $user_id, 'minutes' => $minutes]);
    echo json_encode([
        "status" => false,
        "code"   => 429,
        "msg"    => "Too many wrong passwords. Try again in $minutes minute(s).",
        "data"   => null,
    ]);
    sqlsrv_close($con);
    exit;
}

if (!fogshield_password_check($user['password'] ?? null, $pass)) {
    fogshield_login_failed($con, $user);
    fogshield_audit($con, $user_id, null, 'login', 'failed', ['reason' => 'wrong password']);
    fogshield_log('login', "Login failed - invalid password", ['usr_id' => $user_id]);
    echo json_encode(["status" => false, "code" => 401, "msg" => "Invalid mobile or password", "data" => null]);
    sqlsrv_close($con);
    exit;
}

fogshield_password_upgrade($con, $user_id, (string)$user['password'], $pass);
fogshield_login_succeeded($con, $user_id);

try {
    $session = fogshield_issue_session($con, $user, $dev_info !== '' ? $dev_info : ($user['dev_info'] ?? null), $clientIp);
} catch (RuntimeException $e) {
    fogshield_log('login', "ERROR: Could not issue session", ['error' => $e->getMessage(), 'db' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Server configuration error", "data" => null]);
    sqlsrv_close($con);
    exit;
}

if ($dev_id !== '') {
    $tok = fogshield_save_session_device_token(
        $con,
        $user_id,
        $dev_id,
        $session['session_id'] > 0 ? $session['session_id'] : null,
        $platform !== '' ? $platform : null
    );
    fogshield_log('login', $tok ? "Device token stored" : "WARNING: Failed to store device token",
        $tok ? ['user_id' => $user_id] : ['error' => sqlsrv_errors()]);
}

fogshield_cleanup_sessions($con);

$publicRow = fogshield_public_user($user);
fogshield_audit($con, $user_id, null, 'login', 'ok');
fogshield_log('login', "Login successful", ['usr_id' => $user_id]);

echo json_encode([
    "status"       => true,
    "code"         => 200,
    "msg"          => "Login successful",
    "data"         => $publicRow,
    "token"        => $session['token'],
    "expires_at"   => $session['expires_at'],
    "vendor_added" => !empty($publicRow['vendor_name']),
]);

sqlsrv_close($con);
