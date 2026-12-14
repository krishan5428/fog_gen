<?php
// fogshield/delete_panel.php — soft-delete the user's own panel.
// Status becomes 'DELETED' (the row stays so the same hardware gets its old
// number back if re-added), routing + zone/event maps + G4 state baseline are
// removed so alerts stop routing, while tbl_fogshield_logs history is kept.
include("../../common/db.php");
@include_once("../../common/fcm.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
require_once(__DIR__ . '/notification_helper.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Only POST allowed", "data" => null]);
    exit;
}

$authUser = requireUser($con, true);
$usr_id   = (string)$authUser['usr_id'];
$pnl_id   = $_POST['pnl_id'] ?? null;
if (!$pnl_id) {
    echo json_encode(["status" => false, "code" => 422, "msg" => "pnl_id is required", "data" => null]);
    sqlsrv_close($con);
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
    echo json_encode(["status" => false, "code" => 404, "msg" => "Panel not found", "data" => null]);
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
    echo json_encode(["status" => false, "code" => 500, "msg" => "Delete failed", "data" => null]);
    sqlsrv_close($con);
    exit;
}

if (!empty($pnl_acc_no)) {
    sqlsrv_query($con, "DELETE FROM tbl_pnl_map WHERE panel_id = ? AND app_name = 'fogshield'", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_zone_map WHERE panel_id = ?", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_event_map WHERE panel_id = ?", [$pnl_acc_no]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_4gcom_panel_state WHERE panel_id = ?", [$pnl_acc_no]);
}

fogshield_audit($con, (int)$usr_id, (int)$pnl_id, 'delete_panel', 'ok', [
    'pnl_acc_no' => $pnl_acc_no,
    'permanent'  => $permanent,
]);

fogshield_send_hub_changed($con, (int)$usr_id, 'panel_deleted', (string)($pnl_acc_no ?? ''));

fogshield_log('panel_delete', "Panel deleted", ['pnl_id' => $pnl_id, 'usr_id' => $usr_id, 'pnl_acc_no' => $pnl_acc_no, 'permanent' => $permanent]);
echo json_encode([
    "status"    => true,
    "code"      => 200,
    "msg"       => "Panel deleted successfully",
    "data"      => ["pnl_id" => (int)$pnl_id, "permanent" => $permanent],
    "permanent" => $permanent,
]);
sqlsrv_close($con);
