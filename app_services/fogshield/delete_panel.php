<?php
// fogshield/delete_panel.php — soft-delete the user's own panel.
// Like firenex/delete_panel.php for the owner: status = 'DELETED' (the row
// stays so the same hardware gets its old number back if re-added), then the
// routing row, zone names, custom event names, logs and G4 state baseline
// are removed so a future
// panel given the same number starts clean.
// Not copied from FireNex: the "panel not found → delete all of this user's
// share rows" branch (no sharing in phase 1, and it removed unrelated shares).
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "msg" => "Only POST allowed"]);
    exit;
}

$pnl_id = $_POST['pnl_id'] ?? null;
$usr_id = fogshield_resolve_user_id($con);
if (!$pnl_id || $usr_id === '') {
    echo json_encode(["status" => false, "msg" => "pnl_id and usr_id are required"]);
    exit;
}

fogshield_log('panel_delete', "Delete attempt", ['pnl_id' => $pnl_id, 'usr_id' => $usr_id]);

$live = fogshield_live_status_sql();
$stmt = sqlsrv_query($con,
    "SELECT pnl_acc_no FROM tbl_panel_fogshield
     WHERE pnl_id = ? AND CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND $live",
    [(int)$pnl_id, $usr_id]);
$row = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
if (!$row) {
    fogshield_log('panel_delete', "Panel not found", ['pnl_id' => $pnl_id, 'usr_id' => $usr_id]);
    echo json_encode(["status" => false, "msg" => "Panel not found"]);
    sqlsrv_close($con);
    exit;
}
$pnl_acc_no = $row['pnl_acc_no'];

// permanent=1: the app is undoing a G4 add that failed verification. Remove
// the row for good, but only if it is fresh (≤ 10 min) and has no alerts —
// otherwise fall back to the normal soft delete, so no history is lost.
$permanent = false;
if (($_POST['permanent'] ?? '') === '1') {
    $cStmt = sqlsrv_query($con, "SELECT c_on FROM tbl_panel_fogshield WHERE pnl_id = ?", [(int)$pnl_id]);
    $cRow  = $cStmt ? sqlsrv_fetch_array($cStmt, SQLSRV_FETCH_ASSOC) : null;
    $c_on  = $cRow['c_on'] ?? null;
    $created = $c_on instanceof DateTimeInterface ? $c_on->getTimestamp() : strtotime((string)$c_on);
    $age = $created ? time() - $created : null;
    if ($age !== null && $age >= -60 && $age <= 600) {
        $since = date('Y-m-d H:i:s', $created);
        $lStmt = sqlsrv_query($con,
            "SELECT TOP 1 id FROM tbl_fogshield_logs WHERE panel_id = ? AND c_on >= ?", [$pnl_acc_no, $since]);
        $permanent = $lStmt !== false && !sqlsrv_fetch_array($lStmt, SQLSRV_FETCH_ASSOC);
    }
    fogshield_log('panel_delete', $permanent ? "Permanent delete (failed add)" : "Permanent refused → soft delete",
        ['pnl_id' => $pnl_id, 'age_s' => $age]);
}

$del = $permanent
    ? sqlsrv_query($con,
        "DELETE FROM tbl_panel_fogshield
         WHERE pnl_id = ? AND CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR)",
        [(int)$pnl_id, $usr_id])
    : sqlsrv_query($con,
        "UPDATE tbl_panel_fogshield SET status = 'DELETED'
         WHERE pnl_id = ? AND CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR)",
        [(int)$pnl_id, $usr_id]);
if (!$del || sqlsrv_rows_affected($del) < 1) {
    fogshield_log('panel_delete', "ERROR: delete failed", ['pnl_id' => $pnl_id, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "msg" => "Delete failed"]);
    sqlsrv_close($con);
    exit;
}

if (!empty($pnl_acc_no)) {
    sqlsrv_query($con, "DELETE FROM tbl_pnl_map WHERE panel_id = ? AND app_name = 'fogshield'", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_zone_map WHERE panel_id = ?", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_event_map WHERE panel_id = ?", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_logs WHERE panel_id = ?", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_4gcom_panel_state WHERE panel_id = ?", [$pnl_acc_no]);
}

fogshield_log('panel_delete', "Panel deleted", ['pnl_id' => $pnl_id, 'usr_id' => $usr_id, 'pnl_acc_no' => $pnl_acc_no, 'permanent' => $permanent]);
echo json_encode(["status" => true, "msg" => "Panel deleted successfully", "permanent" => $permanent]);
sqlsrv_close($con);
