<?php
// fogshield/del_user.php — soft-delete account (status = 'STOP') after
// verifying password, revoking all sessions + device tokens, soft-deleting
// owned panels, and removing their tbl_pnl_map routes so no post-delete
// alerts ever fire. Looks up mobile in both normalized and raw forms.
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
if ($mobile !== $rawMobile) {
    $uStmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, password FROM tbl_fogshield_users
         WHERE (mobile = ? OR mobile = ?) AND status = 'ACTIVE'
         ORDER BY CASE WHEN mobile = ? THEN 0 ELSE 1 END",
        [$mobile, $rawMobile, $mobile]
    );
} else {
    $uStmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 usr_id, password FROM tbl_fogshield_users
         WHERE mobile = ? AND status = 'ACTIVE'",
        [$mobile]
    );
}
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

    // Soft-delete owned panels and remove their FogShield routing rows so
    // alerts never route to a deleted account.
    $live = fogshield_live_status_sql();
    $pStmt = sqlsrv_query(
        $con,
        "SELECT pnl_acc_no FROM tbl_panel_fogshield
         WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND $live",
        [$usrId]
    );
    $accNos = [];
    while ($pStmt && ($pRow = sqlsrv_fetch_array($pStmt, SQLSRV_FETCH_ASSOC))) {
        if (!empty($pRow['pnl_acc_no'])) {
            $accNos[] = (string)$pRow['pnl_acc_no'];
        }
    }
    sqlsrv_query(
        $con,
        "UPDATE tbl_panel_fogshield SET status = 'DELETED'
         WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND $live",
        [$usrId]
    );
    foreach (array_values(array_unique($accNos)) as $accNo) {
        sqlsrv_query(
            $con,
            "DELETE FROM tbl_pnl_map WHERE panel_id = ? AND app_name = 'fogshield'",
            [$accNo]
        );
    }

    fogshield_audit($con, $usrId, null, 'delete_account', 'ok', ['panels_stopped' => count($accNos)]);
    fogshield_log('user_delete', "Account stopped", ['usr_id' => $usrId, 'panels_stopped' => count($accNos)]);
    echo json_encode(["status" => true, "msg" => "ok"]);
} else {
    echo json_encode(["status" => false, "msg" => "Invalid Mobile or Password"]);
}
sqlsrv_close($con);
