<?php
// fogshield/health.php — Phase 7.3: read-only liveness & DB readiness endpoint.
// Allows GET and HEAD only. Never exposes secrets, paths, PII, or SQL details.

ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

$method = strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET'));
if ($method !== 'GET' && $method !== 'HEAD') {
    http_response_code(405);
    echo json_encode([
        'status' => false,
        'code'   => 405,
        'msg'    => 'Method not allowed',
        'data'   => null,
    ]);
    if ($con) {
        @sqlsrv_close($con);
    }
    exit;
}

$dbOk = false;
if ($con) {
    $stmt = @sqlsrv_query($con, "SELECT 1 AS ok");
    if ($stmt !== false) {
        $row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC);
        if (is_array($row) && (int)($row['ok'] ?? 0) === 1) {
            $dbOk = true;
        }
    }
}

$logRoot = fogshield_log_root();
$logsWritable = is_dir($logRoot) ? is_writable($logRoot) : is_writable(dirname($logRoot));
$jwtConfigured = strlen(fogshield_jwt_secret()) >= 32;

if (!$dbOk) {
    fogshield_log('health', 'ERROR: DB probe failed', [
        'connected' => (bool)$con,
        'errors'    => function_exists('sqlsrv_errors') ? sqlsrv_errors() : null,
    ]);
    http_response_code(503);
    if ($method !== 'HEAD') {
        echo json_encode([
            'status' => false,
            'code'   => 503,
            'msg'    => 'Service unavailable',
            'data'   => [
                'service'       => 'fogshield',
                'db'            => false,
                'logs_writable' => $logsWritable,
            ],
        ]);
    }
    if ($con) {
        @sqlsrv_close($con);
    }
    exit;
}

http_response_code(200);
if ($method !== 'HEAD') {
    echo json_encode([
        'status' => true,
        'code'   => 200,
        'msg'    => 'OK',
        'data'   => [
            'service'        => 'fogshield',
            'db'             => true,
            'logs_writable'  => $logsWritable,
            'jwt_configured' => $jwtConfigured,
            'retention_days' => fogshield_log_retention_days(),
            'time'           => date(DATE_ATOM),
        ],
    ]);
}

if ($con) {
    @sqlsrv_close($con);
}
