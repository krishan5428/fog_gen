<?php
// fogshield/del_user.php — soft-delete account (status = 'STOP') after
// verifying password (supports both bcrypt hashes and legacy plaintext rows)
// and revoking all sessions + device tokens.
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "msg" => "Invalid request method. Please use POST."]);
    exit;
}

$authUser = requireUser($con, false);

$rawMobile = trim((string)($_POST['mobile'] ?? ''));
$pass      = trim((string)($_POST['pass'] ?? ''));
if ($rawMobile === '' || $pass === '') {
    echo json_encode(["status" => false, "msg" => "Mobile and Password are required"]);
    sqlsrv_close($con);
    exit;
}

$mobile = fogshield_normalize_mobile($rawMobile) ?? $rawMobile;
$uStmt = sqlsrv_query(
    $con,
    "SELECT TOP 1 usr_id, password FROM tbl_fogshield_users
     WHERE mobile = ? AND status = 'ACTIVE'",
    [$mobile]
);
$user = $uStmt ? sqlsrv_fetch_array($uStmt, SQLSRV_FETCH_ASSOC) : null;

if (!$user || !fogshield_password_check($user['password'] ?? null, $pass)) {
    echo json_encode(["status" => false, "msg" => "Invalid Mobile or Password"]);
    sqlsrv_close($con);
    exit;
}

$usrId = (int)$user['usr_id'];
if ($authUser !== null && (int)$authUser['usr_id'] !== $usrId) {
    echo json_encode(["status" => false, "code" => 403, "msg" => "Not authorized"]);
    sqlsrv_close($con);
    exit;
}

$stmt = sqlsrv_query($con, "UPDATE tbl_fogshield_users SET status = 'STOP' WHERE usr_id = ?", [$usrId]);
if (!$stmt) {
    fogshield_log('user_delete', "ERROR: delete failed", ['usr_id' => $usrId, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "msg" => "Execution error"]);
} elseif (sqlsrv_rows_affected($stmt) > 0) {
    fogshield_revoke_all_sessions($con, $usrId);
    fogshield_audit($con, $usrId, null, 'delete_account', 'ok');
    fogshield_log('user_delete', "Account stopped", ['usr_id' => $usrId]);
    echo json_encode(["status" => true, "msg" => "ok"]);
} else {
    echo json_encode(["status" => false, "msg" => "Invalid Mobile or Password"]);
}
sqlsrv_close($con);
