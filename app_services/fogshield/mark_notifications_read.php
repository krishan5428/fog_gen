<?php
// fogshield/mark_notifications_read.php — marks one or all unread notifications
// as read for the acting user.
// Method: POST
// Params: id (optional int; omit or set all=1 to mark all unread as read)
// Response: { status, code, msg, updated }

include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');
header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(['status' => false, 'code' => 405, 'msg' => 'Only POST allowed', 'data' => null]);
    exit;
}

$authUser = requireUser($con, true);
$usr_id = (string)$authUser['usr_id'];

$notifId = isset($_POST['id']) && $_POST['id'] !== '' ? (int)$_POST['id'] : 0;
$now = date('Y-m-d H:i:s');

if ($notifId > 0) {
    $stmt = sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_notifications
         SET is_read = 1, read_at = ?
         WHERE id = ? AND CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND is_read = 0",
        [$now, $notifId, $usr_id]
    );
} else {
    $stmt = sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_notifications
         SET is_read = 1, read_at = ?
         WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND is_read = 0",
        [$now, $usr_id]
    );
}

if ($stmt === false) {
    fogshield_log('notifications', 'ERROR: mark_notifications_read failed', ['usr_id' => $usr_id, 'id' => $notifId, 'error' => sqlsrv_errors()]);
    echo json_encode(['status' => false, 'code' => 500, 'msg' => 'Update failed', 'data' => null]);
    sqlsrv_close($con);
    exit;
}

$updated = (int)sqlsrv_rows_affected($stmt);

echo json_encode([
    'status'  => true,
    'code'    => 200,
    'msg'     => 'Marked as read',
    'data'    => ['updated' => $updated],
    'updated' => $updated,
]);
sqlsrv_close($con);
