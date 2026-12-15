<?php
// fogshield/signup_email_code.php — sends a 6-digit email verification code
// before signup.php creates the account. Rejects mobiles that already belong
// to an ACTIVE user (409).

ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

include("../../common/db.php");
require_once(__DIR__ . '/email_otp_helper.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Invalid request method"]);
    exit;
}

$email = trim((string)($_POST['email'] ?? ''));
$rawMobile = trim((string)($_POST['mobile'] ?? ''));

if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "Valid email address is required."]);
    sqlsrv_close($con);
    exit;
}

$mobile = null;
if ($rawMobile !== '') {
    $mobile = fogshield_normalize_mobile($rawMobile) ?? $rawMobile;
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
        fogshield_log('signup_otp', "Rejected duplicate mobile", ['mobile' => $mobile]);
        echo json_encode([
            "status" => false,
            "code"   => 409,
            "msg"    => "Mobile number is already registered. Please log in.",
        ]);
        sqlsrv_close($con);
        exit;
    }
}

$clientIp = fogshield_client_ip();
$throttle = fogshield_email_code_throttle($con, 'signup', $email, $clientIp);
if ($throttle !== null) {
    fogshield_log('signup_otp', "Rejected: OTP limit reached", ['email' => $email]);
    echo json_encode(["status" => false, "code" => $throttle['code'], "msg" => $throttle['msg']]);
    sqlsrv_close($con);
    exit;
}

$created = fogshield_create_email_code($con, 'signup', $email, $mobile, $clientIp);
if (!$created) {
    fogshield_log('signup_otp', "ERROR: could not create code", ['email' => $email, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Server error. Please try again."]);
    sqlsrv_close($con);
    exit;
}

$subject = "Securico FogShield Verification Code";
$body = "Your Securico FogShield verification code is:\n\n"
    . $created['code']
    . "\n\nThis code expires in " . fogshield_duration_text(FOGSHIELD_OTP_TTL_SECONDS) . ".";

if (!fogshield_send_mail($email, $subject, $body)) {
    fogshield_consume_email_code($con, $created['id']);
    fogshield_log('signup_otp', "ERROR: email not sent", ['email' => $email]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Failed to send verification email. Please try again."]);
    sqlsrv_close($con);
    exit;
}

fogshield_log('signup_otp', "OTP sent", ['email' => $email, 'mobile' => $mobile]);
echo json_encode([
    "status" => true,
    "code"   => 200,
    "msg"    => "Verification code sent to your email.",
]);
sqlsrv_close($con);
