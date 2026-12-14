<?php
// fogshield/signup.php — Phase 3: reject active duplicate mobiles (409),
// verify email OTP (tbl_fogshield_email_codes), store bcrypt password,
// issue session JWT + bind FCM device token for immediate auto-login.

include("../../common/db.php");
require_once(__DIR__ . '/email_otp_helper.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method"]);
    exit;
}

$name      = trim((string)($_POST['name'] ?? ''));
$rawMobile = trim((string)($_POST['mobile'] ?? ''));
$email     = trim((string)($_POST['email'] ?? ''));
$password  = trim((string)($_POST['password'] ?? ''));
$otp       = trim((string)($_POST['otp'] ?? ($_POST['code'] ?? ($_POST['email_code'] ?? ''))));
$devInfo   = trim((string)($_POST['dev_info'] ?? ''));
$devId     = trim((string)($_POST['dev_id'] ?? ($_POST['device_token'] ?? ($_POST['device_id'] ?? ''))));
$platform  = trim((string)($_POST['platform'] ?? ($_POST['os'] ?? '')));

if ($rawMobile === '' || $password === '' || $email === '') {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Mobile, email and password are required"]);
    sqlsrv_close($con);
    exit;
}

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Valid email address is required."]);
    sqlsrv_close($con);
    exit;
}

$mobile = fogshield_normalize_mobile($rawMobile);
if ($mobile === null) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Enter a valid mobile number."]);
    sqlsrv_close($con);
    exit;
}

fogshield_log('signup', "Signup request", ['mobile' => $mobile, 'email' => $email]);

$dupStmt = $mobile !== $rawMobile
    ? sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id FROM tbl_fogshield_users WHERE (mobile = ? OR mobile = ?) AND status = 'ACTIVE'",
        [$mobile, $rawMobile]
    )
    : sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id FROM tbl_fogshield_users WHERE mobile = ? AND status = 'ACTIVE'",
        [$mobile]
    );

if ($dupStmt && sqlsrv_has_rows($dupStmt)) {
    fogshield_log('signup', "Rejected duplicate active mobile", ['mobile' => $mobile]);
    echo json_encode([
        "status" => false,
        "code"   => 409,
        "msg"    => "Mobile number is already registered. Please log in.",
    ]);
    sqlsrv_close($con);
    exit;
}

$otpCheck = fogshield_verify_email_code($con, 'signup', $email, $otp);
if (!$otpCheck['ok']) {
    fogshield_log('signup', "OTP check failed", ['mobile' => $mobile, 'email' => $email, 'reason' => $otpCheck['msg']]);
    echo json_encode([
        "status" => false,
        "code"   => $otpCheck['code'],
        "msg"    => $otpCheck['msg'],
    ]);
    sqlsrv_close($con);
    exit;
}

$now = date('Y-m-d H:i:s');
$hash = fogshield_password_store($password);

$stmt = sqlsrv_query(
    $con,
    "INSERT INTO tbl_fogshield_users (name, mobile, email, password, dev_info, status, enrolled_on, c_on)
     OUTPUT INSERTED.usr_id
     VALUES (?, ?, ?, CAST(? AS VARCHAR(255)), ?, 'ACTIVE', ?, ?)",
    [$name, $mobile, $email, $hash, $devInfo, $now, $now]
);

if (!$stmt) {
    fogshield_log('signup', "ERROR: Signup failed", ['error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Registration failed"]);
    sqlsrv_close($con);
    exit;
}

$insRow = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC);
$usrId = (int)($insRow['usr_id'] ?? 0);
if ($usrId <= 0) {
    $uStmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id FROM tbl_fogshield_users WHERE mobile = ? AND status = 'ACTIVE' ORDER BY usr_id DESC",
        [$mobile]
    );
    $uRow = $uStmt ? sqlsrv_fetch_array($uStmt, SQLSRV_FETCH_ASSOC) : null;
    $usrId = (int)($uRow['usr_id'] ?? 0);
}

$userRow = [
    'usr_id'      => $usrId,
    'name'        => $name,
    'email'       => $email,
    'mobile'      => $mobile,
    'status'      => 'ACTIVE',
    'dev_info'    => $devInfo,
    'enrolled_on' => $now,
    'c_on'        => $now,
    'vendor_name' => '',
];

$token = '';
$expiresAt = '';
if ($usrId > 0) {
    try {
        $session = fogshield_issue_session($con, $userRow, $devInfo !== '' ? $devInfo : null, fogshield_client_ip());
        $token = $session['token'];
        $expiresAt = $session['expires_at'];
        if ($devId !== '') {
            fogshield_save_session_device_token(
                $con,
                $usrId,
                $devId,
                $session['session_id'] > 0 ? $session['session_id'] : null,
                $platform !== '' ? $platform : null
            );
        }
    } catch (RuntimeException $e) {
        // Account created, but session couldn't be issued — client falls back to Login.
        fogshield_log('signup', "WARNING: Created user but session failed", ['usr_id' => $usrId, 'error' => $e->getMessage()]);
    }
}

fogshield_audit($con, $usrId > 0 ? $usrId : null, null, 'signup', 'ok');
fogshield_log('signup', "User registered successfully", ['usr_id' => $usrId, 'mobile' => $mobile]);

echo json_encode([
    "status"       => true,
    "code"         => 200,
    "msg"          => "User registered successfully",
    "data"         => fogshield_public_user($userRow),
    "token"        => $token,
    "expires_at"   => $expiresAt,
    "vendor_added" => false,
]);

sqlsrv_close($con);
