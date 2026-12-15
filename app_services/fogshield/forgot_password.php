<?php
// fogshield/forgot_password.php — Phase 3: sends a 6-digit OTP to the user's
// registered email instead of emailing plaintext passwords (and removes the
// support BCC). Accepts mobile number or email address.

ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

include("../../common/db.php");
require_once __DIR__ . '/email_otp_helper.php';
header('Content-Type: application/json');

function fs_forgot_log($message, $identifier) {
    fogshield_log('forgot_password', $message, ['identifier' => $identifier]);
}

function fs_json($status, $msg, $extra = []) {
    echo json_encode(array_merge(["status" => $status, "msg" => $msg], $extra));
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    fs_json(false, "Invalid request method.", ["code" => 405]);
}

$rawIdentifier = trim((string)($_POST['mobile'] ?? ($_POST['login_id'] ?? ($_POST['email'] ?? ''))));
if ($rawIdentifier === '') {
    fs_forgot_log("Rejected: no mobile or email", '');
    fs_json(false, "Mobile number or email is required.", ["code" => 422]);
}

if (strpos($rawIdentifier, '@') !== false) {
    $stmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, email, mobile FROM tbl_fogshield_users
         WHERE LOWER(email) = LOWER(?) AND status = 'ACTIVE'",
        [$rawIdentifier]
    );
} else {
    $mobile = fogshield_normalize_mobile($rawIdentifier) ?? $rawIdentifier;
    $stmt = $mobile !== $rawIdentifier
        ? sqlsrv_query(
            $con,
            "SELECT TOP 1 usr_id, email, mobile FROM tbl_fogshield_users
             WHERE (mobile = ? OR mobile = ?) AND status = 'ACTIVE'
             ORDER BY CASE WHEN mobile = ? THEN 0 ELSE 1 END",
            [$mobile, $rawIdentifier, $mobile]
        )
        : sqlsrv_query(
            $con,
            "SELECT TOP 1 usr_id, email, mobile FROM tbl_fogshield_users
             WHERE mobile = ? AND status = 'ACTIVE'",
            [$mobile]
        );
}

if ($stmt === false) {
    error_log("SQL Error: " . print_r(sqlsrv_errors(), true));
    fs_forgot_log("ERROR: query failed", $rawIdentifier);
    fs_json(false, "Server error.", ["code" => 500]);
}

$row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC);
if (!$row) {
    fs_forgot_log("User not found", $rawIdentifier);
    fs_json(false, "Invalid Mobile or Email - User not found.", ["code" => 404]);
}

$usrId = (int)($row['usr_id'] ?? 0);
$email = trim((string)($row['email'] ?? ''));
$userMobile = trim((string)($row['mobile'] ?? ''));

if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    fs_forgot_log("Rejected: no valid email on file", $rawIdentifier);
    fs_json(false, "Invalid or missing registered email.", ["code" => 422]);
}

$clientIp = fogshield_client_ip();
$throttle = fogshield_email_code_throttle($con, 'reset', $email, $clientIp);
if ($throttle !== null) {
    fs_forgot_log("Rejected: OTP limit reached", $rawIdentifier);
    fs_json(false, $throttle['msg'], ["code" => $throttle['code']]);
}

$created = fogshield_create_email_code($con, 'reset', $email, $userMobile !== '' ? $userMobile : null, $clientIp);
if (!$created) {
    fs_forgot_log("ERROR: could not store reset OTP", $rawIdentifier);
    fs_json(false, "Server error.", ["code" => 500]);
}

$subject = "Securico FogShield Password Reset Code";
$body = "Your password reset code for the Securico FogShield app is:\n\n"
    . $created['code']
    . "\n\nThis code expires in " . fogshield_duration_text(FOGSHIELD_OTP_TTL_SECONDS) . ". If you did not request this, ignore this email.";

if (fogshield_send_mail($email, $subject, $body)) {
    fogshield_audit($con, $usrId > 0 ? $usrId : null, null, 'forgot_password_otp', 'ok');
    fs_forgot_log("Reset OTP email sent", $rawIdentifier);
    $masked = fogshield_mask_email($email);
    fs_json(true, "Verification code sent to $masked.", [
        "code"         => 200,
        "masked_email" => $masked,
    ]);
}

fogshield_consume_email_code($con, $created['id']);
fs_forgot_log("ERROR: email not sent (mailer)", $rawIdentifier);
fs_json(false, "Failed to send email. Please try again.", ["code" => 500]);
