<?php
// fogshield/get_notifications.php — user's persisted notifications + unread count.
// Method: POST
// Params: Authorization: Bearer <jwt> (preferred) or usr_id (Phase 2-3 fallback)
// Response: { status, code, msg, unread_count, notifications: [...] }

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

$stmt = sqlsrv_query(
    $con,
    "SELECT TOP 100
            id, usr_id, panel_id, site_name, title, body,
            event_code, event_name, category, is_read, read_at, c_on
     FROM tbl_fogshield_notifications
     WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR)
     ORDER BY c_on DESC, id DESC",
    [$usr_id]
);

if ($stmt === false) {
    fogshield_log('notifications', 'ERROR: get_notifications query failed', ['usr_id' => $usr_id, 'error' => sqlsrv_errors()]);
    echo json_encode(['status' => false, 'code' => 500, 'msg' => 'Query failed', 'data' => null]);
    sqlsrv_close($con);
    exit;
}

$notifications = [];
while ($row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC)) {
    $cOn = $row['c_on'] ?? '';
    if ($cOn instanceof DateTimeInterface) {
        $cOn = $cOn->format('Y-m-d H:i:s');
    } elseif ($cOn === null) {
        $cOn = '';
    } else {
        $cOn = (string)$cOn;
    }

    $readAt = $row['read_at'] ?? '';
    if ($readAt instanceof DateTimeInterface) {
        $readAt = $readAt->format('Y-m-d H:i:s');
    } elseif ($readAt === null) {
        $readAt = '';
    } else {
        $readAt = (string)$readAt;
    }

    $notifications[] = [
        'id'         => (int)($row['id'] ?? 0),
        'usr_id'     => (int)($row['usr_id'] ?? 0),
        'panel_id'   => (string)($row['panel_id'] ?? ''),
        'site_name'  => (string)($row['site_name'] ?? ''),
        'title'      => fogshield_fog_wording((string)($row['title'] ?? '')),
        'body'       => fogshield_fog_wording((string)($row['body'] ?? '')),
        'event_code' => (string)($row['event_code'] ?? ''),
        'event_name' => fogshield_fog_wording((string)($row['event_name'] ?? '')),
        'category'   => (string)($row['category'] ?? 'alarm'),
        'is_read'    => (int)($row['is_read'] ?? 0),
        'read_at'    => $readAt,
        'c_on'       => $cOn,
    ];
}

$countStmt = sqlsrv_query(
    $con,
    "SELECT COUNT(*) AS cnt
     FROM tbl_fogshield_notifications
     WHERE CAST(usr_id AS VARCHAR) = CAST(? AS VARCHAR) AND is_read = 0",
    [$usr_id]
);
$unreadCount = 0;
if ($countStmt && ($countRow = sqlsrv_fetch_array($countStmt, SQLSRV_FETCH_ASSOC))) {
    $unreadCount = (int)($countRow['cnt'] ?? 0);
}

echo json_encode([
    'status'        => true,
    'code'          => 200,
    'msg'           => 'Notifications retrieved',
    'data'          => [
        'unread_count'  => $unreadCount,
        'notifications' => $notifications,
    ],
    'unread_count'  => $unreadCount,
    'notifications' => $notifications,
]);
sqlsrv_close($con);
