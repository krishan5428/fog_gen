<?php
// fogshield/get_panels.php — the user's live FogShield panels.
// Response: { status, msg, panels: [ {pnl_id, …, panel_imei, share_status, shared_by} ] }
// (the shape the FogShield app's PanelResponse reads; FireNex returns "data").
// No panel sharing in phase 1: every row is the user's own.
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Only POST allowed", "data" => null]);
    exit;
}

$authUser = requireUser($con, true);
$usr_id = (string)$authUser['usr_id'];

$live = fogshield_live_status_sql();
$stmt = sqlsrv_query($con,
    "SELECT * FROM tbl_panel_fogshield
     WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND $live
     ORDER BY pnl_id ASC",
    [$usr_id]);

if ($stmt === false) {
    fogshield_log('panel_get', "ERROR: query failed", ['usr_id' => $usr_id, 'error' => sqlsrv_errors()]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Query failed", "data" => null]);
    sqlsrv_close($con);
    exit;
}

$panels = [];
while ($row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC)) {
    foreach ($row as $key => $value) {
        if ($value instanceof DateTime) {
            $row[$key] = $value->format('Y-m-d H:i:s');
        } elseif ($value === null) {
            $row[$key] = "";
        }
    }
    $row['share_status'] = 'owner';
    $row['shared_by'] = '';
    $panels[] = $row;
}

echo json_encode([
    "status" => true,
    "code"   => 200,
    "msg"    => count($panels) > 0 ? "Panels retrieved" : "No panels found",
    "data"   => $panels,
    "panels" => $panels,
]);
sqlsrv_close($con);
