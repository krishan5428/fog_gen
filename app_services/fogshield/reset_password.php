<?php
// fogshield/reset_password.php — Phase 3: verifies the 6-digit email OTP
// issued by forgot_password.php, sets a bcrypt-hashed password, clears login
// lockouts, and revokes all existing sessions.

ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

include("../../common/db.php");
require_once __DIR__ . '/email_otp_helper.php';
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method."]);
    exit;
}

$rawIdentifier = trim((string)($_POST['mobile'] ?? ($_POST['login_id'] ?? ($_POST['email'] ?? ''))));
$otp           = trim((string)($_POST['otp'] ?? ($_POST['code'] ?? '')));
$newPassword   = trim((string)($_POST['new_password'] ?? ($_POST['password'] ?? '')));

if ($rawIdentifier === '' || $otp === '' || $newPassword === '') {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Mobile/email, verification code and new password are required."]);
    sqlsrv_close($con);
    exit;
}

// Same rule as the app (6+). Checked before the OTP so a short password
// does not use up one of the 5 tries.
if (strlen($newPassword) < FOGSHIELD_PASSWORD_MIN_LENGTH) {
    echo json_encode([
        "status" => false,
        "code"   => 422,
        "msg"    => "Password must be at least " . FOGSHIELD_PASSWORD_MIN_LENGTH . " characters.",
    ]);
    sqlsrv_close($con);
    exit;
}

if (strpos($rawIdentifier, '@') !== false) {
    $stmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, email FROM tbl_fogshield_users
         WHERE LOWER(email) = LOWER(?) AND status = 'ACTIVE'",
        [$rawIdentifier]
    );
} else {
    $mobile = fogshield_normalize_mobile($rawIdentifier) ?? $rawIdentifier;
    $stmt = $mobile !== $rawIdentifier
        ? sqlsrv_query(
            $con,
            "SELECT TOP 1 usr_id, email FROM tbl_fogshield_users
             WHERE (mobile = ? OR mobile = ?) AND status = 'ACTIVE'
             ORDER BY CASE WHEN mobile = ? THEN 0 ELSE 1 END",
            [$mobile, $rawIdentifier, $mobile]
        )
        : sqlsrv_query(
            $con,
            "SELECT TOP 1 usr_id, email FROM tbl_fogshield_users
             WHERE mobile = ? AND status = 'ACTIVE'",
            [$mobile]
        );
}

$user = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
if (!$user) {
    echo json_encode(["status" => false, "code" => 404, "msg" => "User not found."]);
    sqlsrv_close($con);
    exit;
}

$usrId = (int)$user['usr_id'];
$email = trim((string)($user['email'] ?? ''));
if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Invalid or missing registered email."]);
    sqlsrv_close($con);
    exit;
}

$otpCheck = fogshield_verify_email_code($con, 'reset', $email, $otp);
if (!$otpCheck['ok']) {
    fogshield_audit($con, $usrId, null, 'reset_password', 'failed', ['reason' => $otpCheck['msg']]);
    echo json_encode([
        "status" => false,
        "code"   => $otpCheck['code'],
        "msg"    => $otpCheck['msg'],
    ]);
    sqlsrv_close($con);
    exit;
}

$hash = fogshield_password_store($newPassword);
$up = sqlsrv_query(
    $con,
    "UPDATE tbl_fogshield_users
     SET password = CAST(? AS VARCHAR(255)), failed_logins = 0, locked_until = NULL
     WHERE usr_id = ?",
    [$hash, $usrId]
);

if (!$up) {
    fogshield_log('reset_password', "ERROR: update failed", ['usr_id' => $usrId, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Failed to update password."]);
    sqlsrv_close($con);
    exit;
}

fogshield_revoke_all_sessions($con, $usrId);
fogshield_audit($con, $usrId, null, 'reset_password', 'ok');
fogshield_log('reset_password', "Password reset successfully", ['usr_id' => $usrId]);

echo json_encode([
    "status" => true,
    "code"   => 200,
    "msg"    => "Password reset successfully. Please log in.",
]);
sqlsrv_close($con);
