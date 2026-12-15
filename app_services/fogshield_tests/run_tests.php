<?php
// Tests for app_services/fogshield/*.php — no database needed.
// Run: php app_services/fogshield_tests/run_tests.php
// Each case runs the endpoint in a separate PHP process against a fake
// sqlsrv (fx/common/db.php) and checks the JSON reply + the SQL it sent.

$failures = 0;
$passes = 0;

function run_endpoint($endpoint, $post, $rules = [], $env = []) {
    $log = tempnam(sys_get_temp_dir(), 'fsq');
    $logDir = sys_get_temp_dir() . '/fogshield_test_logs';
    $vars = array_merge([
        'FS_SCENARIO' => json_encode($rules),
        'FS_QUERY_LOG' => $log,
        'FOGSHIELD_LOG_DIR' => $logDir,
        'FOGSHIELD_CONFIG' => __DIR__ . '/fx/config.test.php',
    ], $env);
    $cmd = '';
    foreach ($vars as $k => $v) $cmd .= $k . '=' . escapeshellarg($v) . ' ';
    $cmd .= escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__DIR__ . '/harness.php') . ' '
          . escapeshellarg($endpoint) . ' ' . escapeshellarg(json_encode($post)) . ' 2>&1';
    $out = shell_exec($cmd);
    $queries = [];
    foreach (file($log, FILE_IGNORE_NEW_LINES) ?: [] as $line) $queries[] = json_decode($line, true);
    unlink($log);
    return [json_decode($out, true), $queries, $out];
}

function check($name, $cond, $detail = '') {
    global $failures, $passes;
    if ($cond) { $passes++; echo "  ok   $name\n"; }
    else { $failures++; echo "  FAIL $name" . ($detail !== '' ? "\n       $detail" : '') . "\n"; }
}

function find_query($queries, $regex) {
    foreach ($queries as $q) if (preg_match('/' . $regex . '/i', $q['sql'])) return $q;
    return null;
}

putenv('FOGSHIELD_CONFIG=' . __DIR__ . '/fx/config.test.php');
require_once __DIR__ . '/../fogshield/auth.php';
$makeJwt = fn(int $usrId, string $jti = 'test-jti-1') =>
    fogshield_jwt_encode(['sub' => $usrId, 'jti' => $jti, 'iat' => time(), 'exp' => time() + 3600]);
$sessionRulesFor = fn(int $usrId, int $sessionId = 42, string $mobile = '9000000001') => [
    ['match' => 'FROM tbl_fogshield_sessions WHERE token_hash', 'rows' => [['id' => $sessionId, 'usr_id' => $usrId]]],
    ['match' => "FROM tbl_fogshield_users WHERE usr_id = \\? AND status = 'ACTIVE'", 'rows' => [[
        'usr_id' => $usrId, 'name' => 'User ' . $usrId, 'email' => "u$usrId@x.in",
        'mobile' => $mobile, 'status' => 'ACTIVE', 'dev_info' => null,
        'enrolled_on' => '2026-11-27 10:00:00', 'c_on' => '2026-11-27 10:00:00',
        'vendor_name' => null,
    ]]],
];
$jwt1 = $makeJwt(1, 'jti-u1');
$rules1 = $sessionRulesFor(1, 10);
$env1 = ['FS_AUTH' => "Bearer $jwt1"];

$jwt3 = $makeJwt(3, 'jti-u3');
$rules3 = $sessionRulesFor(3, 30);
$env3 = ['FS_AUTH' => "Bearer $jwt3"];

$jwt4 = $makeJwt(4, 'jti-u4');
$rules4 = $sessionRulesFor(4, 40);
$env4 = ['FS_AUTH' => "Bearer $jwt4"];

$validJwt = $makeJwt(7, 'test-jti-1');
$validSessionRules = $sessionRulesFor(7, 42);
$env7 = ['FS_AUTH' => "Bearer $validJwt"];

$g4 = [
    'usr_id' => '3', 'pnl_type' => '4GCOM', 'panel_name' => 'FIRE PANEL-4 ZONE - F04L G4',
    'panel_imei' => '861919084418721', 'site_name' => 'Site', 'pass' => '001234',
    'pnl_acc_no' => '', 'is_ip_panel' => '0', 'is_ip_gsm_panel' => '0',
];
$insertOk = ['match' => 'INSERT INTO tbl_panel_fogshield', 'rows' => [['pnl_id' => 55]]];

echo "add_panel.php\n";

[$r, $q, $raw] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => [['panel_id' => 100123]]],
    $insertOk,
]), $env3);
check('G4 new: next free number after the highest in tbl_pnl_map', ($r['panel_acc_no'] ?? null) === '100124', $raw);
check('G4 new: returns pnl_id from the insert + standard envelope',
    ($r['pnl_id'] ?? null) === 55 && $r['status'] === true && ($r['code'] ?? null) === 200
    && ($r['data']['pnl_id'] ?? null) === 55);
check('G4 new: panel_id alias = panel_acc_no', ($r['panel_id'] ?? null) === '100124');
check('G4 new: wrapped in SQL transaction + sp_getapplock + audit log',
    find_query($q, '^BEGIN TRANSACTION') && find_query($q, 'sp_getapplock')
    && find_query($q, '^COMMIT TRANSACTION') && find_query($q, 'ROLLBACK TRANSACTION') === null
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'add_panel');
$ins = find_query($q, 'INSERT INTO tbl_panel_fogshield');
check('G4 new: IMEI and 4GCOM stored', $ins && in_array('861919084418721', $ins['params'], true) && in_array('4GCOM', $ins['params'], true));
$map = find_query($q, 'MERGE INTO tbl_pnl_map');
check('G4 new: routed as app fogshield with IMEI', $map && $map['params'][1] === 'fogshield' && $map['params'][3] === '861919084418721');
$z = find_query($q, 'INSERT INTO tbl_fogshield_zone_map');
check('G4 new: default zone names seeded in tbl_fogshield_zone_map (fog column, int usr_id)',
    $z && str_contains($z['sql'], ', fog,') && $z['params'] === ['100124', 3]);
check('Nothing written to tbl_fogshield_event_map (code → name table on the server)', find_query($q, 'tbl_fogshield_event_map') === null);
check('G4 new: no posted/empty pnl_acc_no column duplicated', substr_count($ins['sql'] ?? '', 'pnl_acc_no') === 1);

[$r] = run_endpoint('add_panel.php', array_merge($g4, ['panel_imei' => '']), $rules3, $env3);
check('G4 without IMEI rejected', $r['status'] === false && str_contains($r['msg'], 'panel_imei is required'));

[$r] = run_endpoint('add_panel.php', array_merge($g4, ['pnl_type' => 'FIRE PANEL']), $rules3, $env3);
check('Unknown panel type rejected', $r['status'] === false && str_contains($r['msg'], 'Unknown panel type'));

[$r] = run_endpoint('add_panel.php', $g4);
check('Missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT pnl_id FROM tbl_panel_fogshield WHERE panel_imei', 'rows' => [['pnl_id' => 9]]],
]), $env3);
check('Live duplicate IMEI rejected and rolled back, nothing inserted',
    $r['status'] === false && ($r['code'] ?? null) === 409 && str_contains($r['msg'], 'IMEI')
    && find_query($q, 'INSERT INTO tbl_panel_fogshield') === null && find_query($q, '^ROLLBACK TRANSACTION'));

[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 pnl_acc_no FROM tbl_panel_fogshield WHERE panel_imei', 'rows' => [['pnl_acc_no' => '100050']]],
    $insertOk,
]), $env3);
check('Re-added hardware gets its old FogShield number back', ($r['panel_acc_no'] ?? null) === '100050');

[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 panel_id FROM tbl_pnl_map WHERE imei', 'rows' => [['panel_id' => '100077']]],
    $insertOk,
]), $env3);
check('Hardware known to another app keeps that number', ($r['panel_acc_no'] ?? null) === '100077');

[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => [['panel_id' => 100123]]],
    $insertOk,
]), array_merge($env3, ['FS_LOCKED' => '100124,100125']));
check('Locked numbers are skipped', ($r['panel_acc_no'] ?? null) === '100126');

[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 pnl_acc_no FROM tbl_panel_fogshield WHERE panel_imei', 'rows' => [['pnl_acc_no' => '100050']]],
    ['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => [['panel_id' => 100123]]],
    $insertOk,
]), array_merge($env3, ['FS_LOCKED' => '100050']));
check('A locked old number is not reused', ($r['panel_acc_no'] ?? null) === '100124');

[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => []],
    $insertOk,
]), $env3);
check('Empty map starts at 100001', ($r['panel_acc_no'] ?? null) === '100001');

$sr1 = ['usr_id' => '3', 'pnl_type' => 'FOGGER PANEL', 'panel_name' => 'FogShield Pro',
        'pnl_mac' => '004145098123236254', 'pnl_acc_no' => '999999', 'ip_add' => '1.2.3.4', 'port_no' => '5000',
        'is_ip_gsm_panel' => 'true'];
[$r, $q] = run_endpoint('add_panel.php', $sr1, array_merge($rules3, [$insertOk]), $env3);
check('SR1: keeps the account number read from the panel', ($r['panel_acc_no'] ?? null) === '999999');
$ins = find_query($q, 'INSERT INTO tbl_panel_fogshield');
check('SR1: booleans stored as 1/0', $ins && in_array(1, $ins['params'], true));
$map = find_query($q, 'MERGE INTO tbl_pnl_map');
check('SR1: routed by MAC, no IMEI', $map && $map['params'][3] === null && $map['params'][4] === '004145098123236254');

[$r, $q] = run_endpoint('add_panel.php', $sr1, array_merge($rules3, [
    ['match' => 'SELECT pnl_acc_no FROM tbl_panel_fogshield WHERE pnl_mac', 'rows' => [['pnl_acc_no' => '999999']]],
]), $env3);
check('SR1: live duplicate MAC rejected', $r['status'] === false && ($r['panel_id'] ?? null) === '999999');

// Price-list model code (docs/PLAN_PANEL_MODELS.md) → pnl_model column.
[$r, $q] = run_endpoint('add_panel.php', array_merge($g4, [
    'panel_name' => 'FogShield Pro 4590 cu ft (MG4)', 'pnl_model' => 'SEC FSG1A MG4',
]), array_merge($rules3, [['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => [['panel_id' => 100123]]], $insertOk]), $env3);
$ins = find_query($q, 'INSERT INTO tbl_panel_fogshield');
check('Model code stored in pnl_model', $r['status'] === true && $ins
    && str_contains($ins['sql'], 'pnl_model') && in_array('SEC FSG1A MG4', $ins['params'], true), $ins['sql'] ?? '');
[$r, $q] = run_endpoint('add_panel.php', $sr1, array_merge($rules3, [$insertOk]), $env3);
check('No model code posted (older app) → pnl_model not written',
    !str_contains(find_query($q, 'INSERT INTO tbl_panel_fogshield')['sql'] ?? 'pnl_model', 'pnl_model'));

[$r, $q] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'INSERT INTO tbl_panel_fogshield', 'fail' => true],
]), $env3);
check('Insert failure → rolled back, no routing row written',
    $r['status'] === false && $r['msg'] === 'Failed to add panel'
    && find_query($q, '^ROLLBACK TRANSACTION') && find_query($q, 'MERGE INTO tbl_pnl_map') === null);

[$r, $q] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    $insertOk,
    ['match' => 'MERGE INTO tbl_pnl_map', 'fail' => true],
]), $env3);
check('Routing failure → rolled back, zone map not written',
    $r['status'] === false && ($r['code'] ?? null) === 500
    && find_query($q, '^ROLLBACK TRANSACTION') && find_query($q, '^COMMIT TRANSACTION') === null
    && find_query($q, 'INSERT INTO tbl_fogshield_zone_map') === null);

[$r, $q] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    $insertOk,
    ['match' => 'INSERT INTO tbl_fogshield_zone_map', 'fail' => true],
]), $env3);
check('Zone map failure → rolled back, not committed',
    $r['status'] === false && ($r['code'] ?? null) === 500
    && find_query($q, '^ROLLBACK TRANSACTION') && find_query($q, '^COMMIT TRANSACTION') === null);

[$r, $q] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'sp_getapplock', 'rows' => [['lock_result' => -1]]],
]), $env3);
check('sp_getapplock denied/timeout → rolled back, nothing inserted',
    $r['status'] === false && ($r['code'] ?? null) === 503
    && find_query($q, '^ROLLBACK TRANSACTION') && find_query($q, 'INSERT INTO tbl_panel_fogshield') === null);

[$r] = run_endpoint('add_panel.php', $g4, [], ['FS_METHOD' => 'GET']);
check('GET rejected', $r['status'] === false && $r['msg'] === 'Only POST allowed');

echo "get_panels.php\n";

[$r, $q] = run_endpoint('get_panels.php', ['usr_id' => '999'], array_merge($rules3, [
    ['match' => 'FROM tbl_panel_fogshield', 'rows' => [
        ['pnl_id' => 1, 'site_name' => 'A', 'panel_imei' => null, 'status' => null],
        ['pnl_id' => 2, 'site_name' => 'B', 'panel_imei' => '861919084418721', 'status' => 'ACTIVE'],
    ]],
]), $env3);
check('Returns {status, code, msg, data, panels}',
    $r['status'] === true && ($r['code'] ?? null) === 200 && count($r['panels']) === 2 && count($r['data']) === 2 && isset($r['msg']));
check('NULL columns become ""', $r['panels'][0]['panel_imei'] === '');
check('Every panel is the owner\'s', $r['panels'][1]['share_status'] === 'owner');
$sel = find_query($q, 'FROM tbl_panel_fogshield');
check('Only live panels of authenticated user (ignores spoofed usr_id=999)',
    $sel && str_contains($sel['sql'], "NOT IN ('inactive', 'deleted')") && $sel['params'] === ['3']);

[$r] = run_endpoint('get_panels.php', ['usr_id' => '3']);
check('Missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r] = run_endpoint('get_panels.php', ['usr_id' => '3'], array_merge($rules3, [['match' => 'FROM tbl_panel_fogshield', 'fail' => true]]), $env3);
check('Query failure → status false', $r['status'] === false && $r['msg'] === 'Query failed');

echo "update_panel.php\n";

[$r, $q] = run_endpoint('update_panel.php', ['pnl_id' => '7', 'usr_id' => '999', 'site_name' => 'New', 'is_ip_panel' => 'false'], array_merge($rules3, [
    ['match' => '^\\s*UPDATE tbl_panel_fogshield', 'affected' => 1],
    ['match' => 'SELECT \\* FROM tbl_panel_fogshield', 'rows' => [['pnl_id' => 7, 'site_name' => 'New', 'panel_imei' => null]]],
]), $env3);
check('Success returns the row as data and panelData + writes audit log',
    $r['status'] === true && ($r['code'] ?? null) === 200 && $r['data']['site_name'] === 'New' && $r['panelData']['pnl_id'] === 7
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'update_panel');
$up = find_query($q, '^UPDATE tbl_panel_fogshield');
check('Only posted fields are set; booleans as 1/0; scoped to auth user',
    $up && str_contains($up['sql'], 'site_name = ?') && $up['params'][1] === 0 && end($up['params']) === '3');

[$r, $q] = run_endpoint('update_panel.php', ['pnl_id' => '7', 'pnl_type' => '4GCOM', 'panel_imei' => 'x'], $rules3, $env3);
check('Routing fields (pnl_type, panel_imei) cannot be changed',
    $r['status'] === false && find_query($q, '^UPDATE tbl_panel_fogshield') === null);

[$r] = run_endpoint('update_panel.php', ['pnl_id' => '7', 'usr_id' => '3', 'site_name' => 'X'], array_merge($rules4, [
    ['match' => '^\\s*UPDATE tbl_panel_fogshield', 'affected' => 0],
]), $env4);
check('Someone else\'s / deleted panel → not found (two-account isolation)',
    $r['status'] === false && ($r['code'] ?? null) === 404 && $r['msg'] === 'No matching panel found');

[$r] = run_endpoint('update_panel.php', ['site_name' => 'X'], $rules3, $env3);
check('Missing pnl_id rejected', $r['status'] === false);

[$r] = run_endpoint('update_panel.php', ['pnl_id' => '7', 'usr_id' => '3', 'site_name' => 'X']);
check('Missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

echo "delete_panel.php\n";

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '7', 'usr_id' => '999'], array_merge($rules3, [
    ['match' => 'SELECT pnl_acc_no FROM tbl_panel_fogshield', 'rows' => [['pnl_acc_no' => '100124']]],
    ['match' => "SET status = 'DELETED'", 'affected' => 1],
]), $env3);
check('Soft delete succeeds + writes audit log',
    $r['status'] === true && ($r['code'] ?? null) === 200
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'delete_panel');
check('Routing row removed (fogshield only)', ($m = find_query($q, 'DELETE FROM tbl_pnl_map')) && str_contains($m['sql'], "app_name = 'fogshield'") && $m['params'] === ['100124']);
check('Zone names, custom event names and G4 state removed; log history preserved',
    find_query($q, 'DELETE FROM tbl_fogshield_zone_map') && find_query($q, 'DELETE FROM tbl_fogshield_event_map')
    && find_query($q, 'DELETE FROM tbl_fogshield_4gcom_panel_state')
    && find_query($q, 'DELETE FROM tbl_fogshield_logs') === null);
check('Row is kept (no hard DELETE of the panel)', find_query($q, 'DELETE FROM tbl_panel_fogshield') === null);

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '7', 'usr_id' => '3'], $rules4, $env4);
check('Not the owner / not found (even with spoofed usr_id=3) → nothing deleted',
    $r['status'] === false && $r['msg'] === 'Panel not found' && find_query($q, '^DELETE') === null && find_query($q, "SET status = 'DELETED'") === null);

[$r] = run_endpoint('delete_panel.php', ['pnl_id' => '7', 'usr_id' => '3']);
check('Missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '7'], array_merge($rules3, [
    ['match' => 'SELECT pnl_acc_no FROM tbl_panel_fogshield', 'rows' => [['pnl_acc_no' => '100124']]],
    ['match' => "SET status = 'DELETED'", 'fail' => true],
]), $env3);
check('Delete failure → no cleanup', $r['status'] === false && find_query($q, 'DELETE FROM tbl_pnl_map') === null);

// permanent=1: the app removing a G4 add that failed verification. The row
// goes for good only if it is fresh (≤ 10 min) and has no alert history.
$found = ['match' => 'SELECT pnl_acc_no FROM tbl_panel_fogshield', 'rows' => [['pnl_acc_no' => '200358']]];
$fresh = ['match' => 'SELECT c_on FROM tbl_panel_fogshield', 'rows' => [['c_on' => date('Y-m-d H:i:s', time() - 60)]]];
$old   = ['match' => 'SELECT c_on FROM tbl_panel_fogshield', 'rows' => [['c_on' => date('Y-m-d H:i:s', time() - 3600)]]];
$hard  = ['match' => '^DELETE FROM tbl_panel_fogshield', 'affected' => 1];
$soft  = ['match' => "SET status = 'DELETED'", 'affected' => 1];

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '201', 'permanent' => '1'], array_merge($rules1, [$found, $fresh, $hard, $soft]), $env1);
$d = find_query($q, '^DELETE FROM tbl_panel_fogshield');
check('permanent, fresh, no history → row removed for good (no DELETED row left)',
    $r['status'] === true && ($r['permanent'] ?? null) === true && $d && $d['params'][0] === 201
    && str_contains($d['sql'], 'usr_id') && find_query($q, "SET status = 'DELETED'") === null, json_encode($r));
check('permanent: routing row removed too', (bool)find_query($q, 'DELETE FROM tbl_pnl_map'));

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '201', 'permanent' => '1'], array_merge($rules1, [$found, $old, $hard, $soft]), $env1);
check('permanent, but older than 10 min → soft delete only',
    $r['status'] === true && ($r['permanent'] ?? null) === false
    && find_query($q, '^DELETE FROM tbl_panel_fogshield') === null && find_query($q, "SET status = 'DELETED'"));

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '201', 'permanent' => '1'], array_merge($rules1, [
    $found, $fresh, $hard, $soft,
    ['match' => 'SELECT TOP 1 id FROM tbl_fogshield_logs', 'rows' => [['id' => 5]]],
]), $env1);
check('permanent, but the panel already has alerts → soft delete only (history kept)',
    ($r['permanent'] ?? null) === false && find_query($q, '^DELETE FROM tbl_panel_fogshield') === null);

[$r, $q] = run_endpoint('delete_panel.php', ['pnl_id' => '201'], array_merge($rules1, [$found, $fresh, $hard, $soft]), $env1);
check('No permanent flag (user delete) → soft delete, as before',
    ($r['permanent'] ?? null) === false && find_query($q, '^DELETE FROM tbl_panel_fogshield') === null);

echo "fetch_logs.php\n";

$own = ['match' => 'SELECT TOP 1 pnl_type FROM tbl_panel_fogshield'];
[$r, $q, $raw] = run_endpoint('fetch_logs.php', ['usr_id' => '999', 'pnl_acc_no' => '999999', 'pnl_id' => '7',
    'ip_add' => '', 'port_no' => '', 'pnl_mac' => '', 'pnl_ver' => '', 'pnl_rcvr_no' => '', 'pnl_line_no' => ''], array_merge($rules3, [
    $own + ['rows' => [['pnl_type' => 'FOGGER PANEL']]],
    ['match' => 'FROM tbl_gbl_logs', 'rows' => [
        ['gbl_lg_id' => 9, 'event_name' => 'Panel/Zone 1/Fog Triggered', 'event_time' => '2026-11-25 10:09:15'],
        ['gbl_lg_id' => 8, 'event_name' => '', 'event_time' => null],
    ]],
]), $env3);
check('SR1: empty IP/MAC fields are accepted (old endpoint rejected them)', $r['status'] === true && ($r['code'] ?? null) === 200, $raw);
check('SR1: heartbeat rows left out of the history', ($g = find_query($q, 'FROM tbl_gbl_logs'))
    && stripos($g['sql'], "NOT LIKE 'HBT%'") !== false && stripos($g['sql'], "NOT LIKE '%HEARTBEAT'") !== false, $g['sql'] ?? '');
check('SR1: logs from tbl_gbl_logs, newest first, last 20', ($g = find_query($q, 'FROM tbl_gbl_logs')) && str_contains($g['sql'], 'TOP 20') && $g['params'] === ['999999']);
check('SR1: event name = last segment, time d-m-Y H:i:s (what the app parses)',
    $r['logs'][0]['event_name'] === 'Fog Triggered' && $r['logs'][0]['event_time'] === '25-11-2026 10:09:15');
check('SR1: blank name → "Unknown Panel Event"', $r['logs'][1]['event_name'] === 'Unknown Panel Event' && $r['logs'][1]['event_time'] === '');
[$r] = run_endpoint('fetch_logs.php', ['pnl_acc_no' => '999999'], array_merge($rules3, [
    $own + ['rows' => [['pnl_type' => 'FOGGER PANEL']]],
    ['match' => 'FROM tbl_gbl_logs', 'rows' => [
        ['gbl_lg_id' => 9, 'event_name' => 'Panel/Output 2/EVACUATE', 'event_time' => '2026-11-25 10:09:15'],
        ['gbl_lg_id' => 8, 'event_name' => 'Panel/Zone 1/Evacuation Triggered', 'event_time' => '2026-11-25 10:09:15'],
    ]],
]), $env3);
check('SR1: panel-sent "Evacuate/Evacuation" shown as Trigger Fogger / Fogger triggered',
    $r['logs'][0]['event_name'] === 'Trigger Fogger' && $r['logs'][1]['event_name'] === 'Fogger triggered', json_encode($r['logs'] ?? null));
$o = find_query($q, 'SELECT TOP 1 pnl_type');
check('Only the user\'s own live panel (ignores spoofed usr_id=999)', $o && $o['params'] === ['999999', '3'] && str_contains($o['sql'], "NOT IN ('inactive', 'deleted')"));

[$r, $q] = run_endpoint('fetch_logs.php', ['pnl_acc_no' => '100124'], array_merge($rules3, [
    $own + ['rows' => [['pnl_type' => '4GCOM']]],
    ['match' => 'FROM tbl_fogshield_logs', 'rows' => [
        ['id' => 21, 'event_name' => 'Evacuation', 'c_on' => '2026-11-25 10:09:15', 'status' => 'SENT'],
    ]],
]), $env3);
check('G4: logs from tbl_fogshield_logs (where the G4 handler writes); an old '
    . '"Evacuation" row is shown as "Trigger Fogger"',
    $r['status'] === true && find_query($q, 'FROM tbl_gbl_logs') === null && $r['logs'][0]['event_name'] === 'Trigger Fogger');
check('G4: heartbeat rows left out of the history', ($g = find_query($q, 'FROM tbl_fogshield_logs'))
    && stripos($g['sql'], "NOT LIKE 'HBT%'") !== false && stripos($g['sql'], "NOT LIKE '%HEARTBEAT'") !== false, $g['sql'] ?? '');
check('G4: event_time from c_on in the app\'s format', $r['logs'][0]['event_time'] === '25-11-2026 10:09:15');

[$r, $q] = run_endpoint('fetch_logs.php', ['usr_id' => '3', 'pnl_acc_no' => '999999'], $rules4, $env4);
check('Someone else\'s panel (even with spoofed usr_id=3) → "Panel not found", no logs read',
    $r['status'] === false && $r['msg'] === 'Panel not found' && find_query($q, 'tbl_gbl_logs|tbl_fogshield_logs') === null);

[$r] = run_endpoint('fetch_logs.php', ['usr_id' => '3', 'pnl_acc_no' => '999999']);
check('Missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r] = run_endpoint('fetch_logs.php', [], $rules3, $env3);
check('Missing pnl_acc_no rejected', $r['status'] === false);

[$r] = run_endpoint('fetch_logs.php', ['pnl_acc_no' => '999999'], array_merge($rules3, [
    $own + ['rows' => [['pnl_type' => 'FOGGER PANEL']]],
    ['match' => 'FROM tbl_gbl_logs', 'fail' => true],
]), $env3);
check('Query failure → status false', $r['status'] === false && $r['msg'] === 'Query failed');

echo "users: signup / login / update_user / logout / del_user / forgot_password\n";

$mailLog = tempnam(sys_get_temp_dir(), 'fsm');
[$r, $q] = run_endpoint('signup_email_code.php', ['email' => 'a@x.in', 'mobile' => '+91 90000 00001'], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => []],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 11]]],
], ['FS_MAIL_LOG' => $mailLog]);
$mail = json_decode(trim((string)file_get_contents($mailLog)), true);
unlink($mailLog);
preg_match('/\b(\d{6})\b/', (string)($mail['body'] ?? ''), $mOtp);
$signupOtp = $mOtp[1] ?? '';
check('Signup OTP: sends 6-digit code and stores SHA-256 hash',
    $r['status'] === true && strlen($signupOtp) === 6
    && ($ec = find_query($q, 'INSERT INTO tbl_fogshield_email_codes'))
    && $ec['params'][0] === 'signup' && $ec['params'][3] === hash('sha256', $signupOtp));

[$r, $q] = run_endpoint('signup_email_code.php', ['email' => 'a@x.in', 'mobile' => '9000000001'], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7]]],
]);
check('Signup OTP: active duplicate mobile rejected with 409',
    $r['status'] === false && ($r['code'] ?? null) === 409 && find_query($q, 'INSERT INTO tbl_fogshield_email_codes') === null);

$validSignupCodeRow = [
    'id' => 11,
    'code_hash' => hash('sha256', '123456'),
    'attempts' => 0,
    'expires_at' => date('Y-m-d H:i:s', time() + 600),
];
[$r, $q, $raw] = run_endpoint('signup.php', [
    'name' => 'A', 'mobile' => '+91 90000 00001', 'email' => 'a@x.in',
    'password' => 'p1', 'otp' => '123456', 'dev_info' => 'pixel', 'dev_id' => 'fcm-s1',
], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => []],
    ['match' => 'FROM tbl_fogshield_email_codes', 'rows' => [$validSignupCodeRow]],
    ['match' => 'INSERT INTO tbl_fogshield_users', 'rows' => [['usr_id' => 21]]],
    ['match' => 'INSERT INTO tbl_fogshield_sessions', 'rows' => [['id' => 88]]],
    ['match' => '^UPDATE tbl_fogshield_device_tokens', 'affected' => 0],
]);
$i = find_query($q, 'INSERT INTO tbl_fogshield_users');
check('Signup: verified OTP → inserted ACTIVE with bcrypt hash + JWT auto-login',
    $r['status'] === true && $r['msg'] === 'User registered successfully'
    && $i && $i['params'][1] === '9000000001' && str_starts_with((string)$i['params'][3], '$2y$')
    && substr_count((string)($r['token'] ?? ''), '.') === 2 && ($r['data']['usr_id'] ?? null) === 21, $raw);
check('Signup: no role columns written (table has none)', $i && !str_contains($i['sql'], 'role'));

[$r, $q] = run_endpoint('signup.php', [
    'name' => 'A2', 'mobile' => '9000000001', 'email' => 'a@x.in', 'password' => 'p2', 'otp' => '123456',
], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7]]],
]);
check('Signup: active duplicate mobile rejected with 409, nothing inserted',
    $r['status'] === false && ($r['code'] ?? null) === 409 && find_query($q, 'INSERT INTO tbl_fogshield_users') === null);

[$r, $q] = run_endpoint('signup.php', [
    'name' => 'A', 'mobile' => '9000000001', 'email' => 'a@x.in', 'password' => 'p1', 'otp' => '999999',
], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => []],
    ['match' => 'FROM tbl_fogshield_email_codes', 'rows' => [$validSignupCodeRow]],
]);
check('Signup: wrong OTP rejected, attempts incremented, user not inserted',
    $r['status'] === false && find_query($q, 'INSERT INTO tbl_fogshield_users') === null
    && ($att = find_query($q, 'UPDATE tbl_fogshield_email_codes SET attempts')) && $att['params'][0] === 1);

[$r] = run_endpoint('signup.php', ['mobile' => '9000000001']);
check('Signup: password & email required', $r['status'] === false);

$user = [
    'usr_id' => 7, 'name' => 'A', 'email' => 'a@x.in', 'mobile' => '9000000001',
    'password' => 'p1', 'status' => 'ACTIVE', 'dev_info' => null,
    'enrolled_on' => '2026-11-27 10:00:00', 'c_on' => '2026-11-27 10:00:00',
    'vendor_name' => null, 'failed_logins' => 0, 'locked_until' => null,
];
[$r, $q, $raw] = run_endpoint('login.php', ['mobile' => '+91 90000 00001', 'pass' => 'p1', 'dev_id' => 'fcm-1', 'platform' => 'android'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [$user]],
    ['match' => 'INSERT INTO tbl_fogshield_sessions', 'rows' => [['id' => 42]]],
    ['match' => '^UPDATE tbl_fogshield_device_tokens', 'affected' => 0],
]);
check('Login: returns data + real HS256 JWT + expires_at (password stripped)',
    $r['status'] === true && $r['data']['usr_id'] === 7
    && substr_count((string)($r['token'] ?? ''), '.') === 2
    && !isset($r['data']['password']) && $r['data']['dev_info'] === '' && !empty($r['expires_at']), $raw);
$sessIns = find_query($q, 'INSERT INTO tbl_fogshield_sessions');
check('Login: creates tbl_fogshield_sessions row with SHA-256 token_hash',
    $sessIns && $sessIns['params'][0] === 7 && strlen((string)$sessIns['params'][1]) === 64);
$rehash = find_query($q, 'UPDATE tbl_fogshield_users SET password = CAST');
check('Login: transparently upgrades legacy plaintext password to bcrypt hash',
    $rehash && str_starts_with((string)$rehash['params'][0], '$2y$'));
$tIns = find_query($q, 'INSERT INTO tbl_fogshield_device_tokens');
check('Login: phone token saved with session_id=42 and platform',
    $tIns && $tIns['params'] === [7, 42, 'fcm-1', 'android']);

$hashedUser = array_merge($user, ['password' => password_hash('p1', PASSWORD_DEFAULT)]);
[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'p1'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [$hashedUser]],
    ['match' => 'INSERT INTO tbl_fogshield_sessions', 'rows' => [['id' => 43]]],
]);
check('Login: verifies bcrypt password without re-hashing when current',
    $r['status'] === true && find_query($q, 'UPDATE tbl_fogshield_users SET password') === null);

[$r] = run_endpoint('login.php', ['mobile' => '9000000009', 'pass' => 'x'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => []],
]);
check('Login: unknown mobile → same 401 "Invalid mobile or password" (no user enumeration)',
    $r['status'] === false && ($r['code'] ?? null) === 401 && $r['msg'] === 'Invalid mobile or password');

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_audit_log', 'rows' => [['cnt' => 4, 'oldest_at' => date('Y-m-d H:i:s', time() - 60)]]],
], ['FS_REMOTE_ADDR' => '203.0.113.5']);
check('Login: per-IP failure limit returns 429 before touching user failed_logins (prevents locking another user\'s account)',
    $r['status'] === false && ($r['code'] ?? null) === 429
    && find_query($q, 'SET failed_logins') === null && find_query($q, 'INSERT INTO tbl_fogshield_sessions') === null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser, ['failed_logins' => 4])]],
]);
$lf = find_query($q, 'SET failed_logins = \\?, locked_until = \\?');
check('Login: wrong password returns 401 and locks on 5th failure',
    $r['status'] === false && ($r['code'] ?? null) === 401 && $r['msg'] === 'Invalid mobile or password'
    && $lf && $lf['params'][0] === 5 && $lf['params'][1] !== null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'p1'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser, ['locked_until' => date('Y-m-d H:i:s', time() + 600)])]],
]);
check('Login: locked account returns code 429 and refuses login even with right password',
    $r['status'] === false && ($r['code'] ?? null) === 429 && find_query($q, 'INSERT INTO tbl_fogshield_sessions') === null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser,
        ['failed_logins' => 5, 'locked_until' => date('Y-m-d H:i:s', time() - 60)])]],
]);
$lf = find_query($q, 'SET failed_logins = \\?, locked_until = \\?');
check('Login: after a lock runs out, one wrong password starts a fresh count (no instant re-lock)',
    ($r['code'] ?? null) === 401 && $lf && $lf['params'][0] === 1 && $lf['params'][1] === null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser, ['failed_logins' => 2])]],
]);
$lf = find_query($q, 'SET failed_logins = \\?, locked_until = \\?');
check('Login: failures below the limit keep counting',
    $lf && $lf['params'][0] === 3 && $lf['params'][1] === null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'p1', 'dev_id' => 'fcm-1'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [$hashedUser]],
    ['match' => 'INSERT INTO tbl_fogshield_sessions', 'rows' => []],
]);
check('Login: session row not created → clean 500, no token, no device token saved',
    $r['status'] === false && ($r['code'] ?? null) === 500 && !isset($r['token'])
    && find_query($q, 'INSERT INTO tbl_fogshield_device_tokens') === null);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'p1'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [$hashedUser]],
], ['FOGSHIELD_CONFIG' => '/nonexistent/config.php']);
check('Login: missing jwt_secret fails BEFORE inserting tbl_fogshield_sessions row',
    $r['status'] === false && ($r['code'] ?? null) === 500
    && find_query($q, 'INSERT INTO tbl_fogshield_sessions') === null);

$expiredJwt = fogshield_jwt_encode(['sub' => 7, 'jti' => 'test-jti-1', 'iat' => time() - 7200, 'exp' => time() - 60]);
$parts = explode('.', $validJwt);
$parts[2] = substr($parts[2], 0, -1) . (substr($parts[2], -1) === 'A' ? 'B' : 'A');
$tamperedJwt = implode('.', $parts);

check('JWT helper: valid token decodes, tampered and expired tokens fail',
    fogshield_jwt_decode_verified($validJwt)['sub'] === 7
    && fogshield_jwt_decode_verified($tamperedJwt) === null
    && fogshield_jwt_decode_verified($expiredJwt) === null);
check('Mobile normalizer: +91 / 0 / spaces normalized to 10 digits',
    fogshield_normalize_mobile('+91 98765-43210') === '9876543210'
    && fogshield_normalize_mobile('09876543210') === '9876543210');

$cleanupDir = sys_get_temp_dir() . '/fs_cleanup_' . uniqid();
mkdir($cleanupDir, 0777, true);
putenv('FOGSHIELD_LOG_DIR=' . $cleanupDir);
$cleanupLog = tempnam(sys_get_temp_dir(), 'fsc');
putenv('FS_QUERY_LOG=' . $cleanupLog);
putenv('FS_SCENARIO=[]');
require_once __DIR__ . '/fx/common/db.php';
fogshield_cleanup_sessions($con);
$cQueries = array_map(fn($l) => json_decode($l, true), file($cleanupLog, FILE_IGNORE_NEW_LINES) ?: []);
file_put_contents($cleanupLog, '');
fogshield_cleanup_sessions($con); // same day: throttled
$cQueries2 = array_map(fn($l) => json_decode($l, true), file($cleanupLog, FILE_IGNORE_NEW_LINES) ?: []);
unlink($cleanupLog);
check('Session cleanup: deletes expired/revoked sessions + device tokens, throttled once/day',
    find_query($cQueries, 'DELETE FROM tbl_fogshield_device_tokens')
    && find_query($cQueries, 'DELETE FROM tbl_fogshield_sessions')
    && find_query($cQueries, 'DELETE FROM tbl_fogshield_email_codes')
    && $cQueries2 === []);

[$r, $q] = run_endpoint('get_panels.php', ['usr_id' => '999'], array_merge($validSessionRules, [
    ['match' => 'FROM tbl_panel_fogshield', 'rows' => []],
]), $env7);
$sel = find_query($q, 'FROM tbl_panel_fogshield');
check('Strict auth: Bearer JWT overrides posted usr_id',
    $r['status'] === true && $sel && $sel['params'] === ['7']);

[$r] = run_endpoint('get_panels.php', ['usr_id' => '7'], [], ['FS_AUTH' => "Bearer $tamperedJwt"]);
check('Strict auth: invalid Bearer token rejected with code 401',
    $r['status'] === false && ($r['code'] ?? null) === 401);

[$r] = run_endpoint('get_panels.php', ['usr_id' => '7'], [
    ['match' => 'FROM tbl_fogshield_sessions', 'rows' => []],
], $env7);
check('Strict auth: revoked/missing DB session rejected with code 401',
    $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('update_user.php', ['usr_id' => '999', 'device_id' => 'fcm-2'], array_merge($validSessionRules, [
    ['match' => '^\\s*UPDATE tbl_fogshield_device_tokens', 'affected' => 0],
]), $env7);
check('update_user: token via device_id (what the app\'s splash sends) → saved under JWT user',
    $r['status'] === true && ($r['code'] ?? null) === 200
    && ($t = find_query($q, 'INTO tbl_fogshield_device_tokens')) && $t['params'][0] === 7);

[$r, $q] = run_endpoint('update_user.php', ['usr_id' => '999', 'email' => 'new@x.in'], array_merge($validSessionRules, [
    ['match' => '^\\s*UPDATE tbl_fogshield_users', 'affected' => 1],
]), $env7);
$u = find_query($q, '^UPDATE tbl_fogshield_users');
check('update_user: profile edit (email) saved + audited (ignores spoofed usr_id)',
    $r['status'] === true && $r['message'] === 'Updated successfully' && ($r['msg'] ?? null) === 'Updated successfully'
    && $u && str_contains($u['sql'], 'email = ?') && $u['params'] === ['new@x.in', 7]
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'update_profile');

[$r, $q] = run_endpoint('update_user.php', ['mobile' => '+91 90000 00002'], array_merge($validSessionRules, [
    ['match' => 'WHERE \\(mobile = \\? OR mobile = \\?\\) AND usr_id <> \\?', 'rows' => [['usr_id' => 8]]],
]), $env7);
check('update_user: mobile taken by another user → rejected 409, nothing written',
    $r['status'] === false && ($r['code'] ?? null) === 409 && find_query($q, '^UPDATE tbl_fogshield_users') === null);

[$r, $q] = run_endpoint('update_user.php', ['password' => 'newpass1', 'current_password' => 'oldpass1'], array_merge([
    ['match' => 'SELECT TOP 1 password FROM tbl_fogshield_users', 'rows' => [['password' => password_hash('oldpass1', PASSWORD_DEFAULT)]]],
    ['match' => '^\\s*UPDATE tbl_fogshield_users', 'affected' => 1],
], $validSessionRules), $env7);
check('update_user: password change verifies current_password and revokes other sessions',
    $r['status'] === true && ($rev = find_query($q, 'UPDATE tbl_fogshield_sessions SET revoked = 1')) && $rev['params'] === [7, 42]);

[$r, $q] = run_endpoint('update_user.php', ['password' => 'newpass1', 'current_password' => 'wrong'], array_merge($validSessionRules, [
    ['match' => 'SELECT TOP 1 password FROM tbl_fogshield_users', 'rows' => [['password' => password_hash('oldpass1', PASSWORD_DEFAULT)]]],
]), $env7);
check('update_user: wrong current_password rejected, password unchanged',
    $r['status'] === false && ($r['code'] ?? null) === 401 && find_query($q, '^\\s*UPDATE tbl_fogshield_users') === null);

[$r] = run_endpoint('update_user.php', ['password' => ''], $validSessionRules, $env7);
check('update_user: empty password rejected', $r['status'] === false);
[$r] = run_endpoint('update_user.php', ['role' => 'admin'], $validSessionRules, $env7);
check('update_user: unknown fields only → "Nothing to update"', $r['status'] === false && $r['message'] === 'Nothing to update');
[$r] = run_endpoint('update_user.php', ['usr_id' => '7', 'email' => 'new@x.in']);
check('update_user: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('logout.php', [], $validSessionRules, $env7);
check('Logout (Bearer): revokes session 42 and removes session device tokens even without device_token',
    $r['status'] === true && ($r['code'] ?? null) === 200
    && ($rev = find_query($q, 'UPDATE tbl_fogshield_sessions SET revoked = 1')) && $rev['params'] === [42]
    && ($dt = find_query($q, 'DELETE FROM tbl_fogshield_device_tokens WHERE session_id')) && $dt['params'] === [42]);

[$r] = run_endpoint('logout.php', ['user_id' => '7', 'device_token' => 'fcm-1']);
check('Logout without Bearer token rejected with 401 (legacy fallback removed)',
    $r['status'] === false && ($r['code'] ?? null) === 401);

$longToken = str_repeat('fcm_token_', 3); // >= 20 chars
[$r] = run_endpoint('refresh_device_token.php', ['device_token' => $longToken]);
check('refresh_device_token: missing Bearer token → 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('refresh_device_token.php', ['device_token' => $longToken, 'platform' => 'ios', 'old_token' => 'old_tok_123456789012345'],
    array_merge($validSessionRules, [
        ['match' => '^UPDATE tbl_fogshield_device_tokens', 'affected' => 0],
    ]),
    $env7);
check('refresh_device_token: saves token under session 42 and deletes old_token',
    $r['status'] === true
    && ($ins = find_query($q, 'INSERT INTO tbl_fogshield_device_tokens')) && $ins['params'] === [7, 42, $longToken, 'ios']
    && ($del = find_query($q, 'DELETE FROM tbl_fogshield_device_tokens WHERE device_token = \\? AND user_id = \\?')) && $del['params'][0] === 'old_tok_123456789012345');

[$r, $q] = run_endpoint('refresh_device_token.php', ['device_token' => $longToken],
    array_merge($validSessionRules, [
        ['match' => 'SELECT TOP 1 1 AS found FROM tbl_fogshield_device_tokens', 'rows' => [['found' => 1]]],
    ]),
    $env7);
check('refresh_device_token: refuses to steal token held by another live session (409)',
    $r['status'] === false && ($r['code'] ?? null) === 409 && find_query($q, 'INSERT INTO tbl_fogshield_device_tokens') === null);

[$r, $q] = run_endpoint('del_user.php', ['mobile' => '+91 90000 00001', 'pass' => 'p1'], [
    ['match' => 'SELECT TOP 1 usr_id, password FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'password' => password_hash('p1', PASSWORD_DEFAULT)]]],
    ['match' => "SET status = 'STOP'", 'affected' => 1],
    ['match' => 'SELECT pnl_acc_no FROM tbl_panel_fogshield', 'rows' => [['pnl_acc_no' => '100001']]],
]);
check('Delete account: status STOP, revokes sessions, stops panels and cleans tbl_pnl_map',
    $r['status'] === true && find_query($q, "UPDATE tbl_fogshield_users SET status = 'STOP'")
    && find_query($q, 'UPDATE tbl_fogshield_sessions SET revoked = 1')
    && find_query($q, "UPDATE tbl_panel_fogshield SET status = 'DELETED'")
    && ($pm = find_query($q, 'DELETE FROM tbl_pnl_map')) && $pm['params'] === ['100001']);
[$r] = run_endpoint('del_user.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'SELECT TOP 1 usr_id, password FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'password' => password_hash('p1', PASSWORD_DEFAULT)]]],
]);
check('Delete account: wrong password → refused', $r['status'] === false && $r['msg'] === 'Invalid Mobile or Password');

$mailLog = tempnam(sys_get_temp_dir(), 'fsm');
[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 15]]],
], ['FS_MAIL_LOG' => $mailLog]);
$mail = json_decode(trim((string)file_get_contents($mailLog)), true);
unlink($mailLog);
preg_match('/\b(\d{6})\b/', (string)($mail['body'] ?? ''), $fOtp);
check('Forgot password: emails 6-digit OTP (no plaintext password), says FogShield',
    $r['status'] === true && $mail && strlen($fOtp[1] ?? '') === 6
    && $mail['to'] === ['a@x.in'] && str_contains($mail['subject'], 'FogShield')
    && !str_contains($mail['body'] . $mail['from'], 'Firenex')
    && ($ec = find_query($q, 'INSERT INTO tbl_fogshield_email_codes')) && $ec['params'][0] === 'reset');

$mailLog = tempnam(sys_get_temp_dir(), 'fsm');
[$r] = run_endpoint('forgot_password.php', ['mobile' => 'a@x.in'], [
    ['match' => 'LOWER\\(email\\) = LOWER', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 16]]],
], ['FS_MAIL_LOG' => $mailLog]);
unlink($mailLog);
check('Forgot password: accepts email identifier too', $r['status'] === true && str_contains((string)($r['masked_email'] ?? ''), '***@x.in'));

// The mailer login comes from config, not from the code.
$credLog = tempnam(sys_get_temp_dir(), 'fsm');
run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 17]]],
], ['FS_MAIL_LOG' => $credLog]);
$mail = json_decode(trim((string)file_get_contents($credLog)), true);
check('Forgot password: SMTP user/password read from config', $mail
    && ($mail['username'] ?? null) === 'test-mailer@example.com' && ($mail['password'] ?? null) === 'test-smtp-pass'
    && str_contains($mail['from'], 'test-mailer@example.com'), json_encode($mail));
unlink($credLog);
$noMail = tempnam(sys_get_temp_dir(), 'fsm');
[, , $raw] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 18]]],
], ['FOGSHIELD_CONFIG' => '/nonexistent/config.php', 'FS_MAIL_LOG' => $noMail]);
// stdout also carries the error_log line here (CLI), so read the JSON line.
$r = json_decode((string)preg_replace('/^.*?(\{.*\})\s*$/s', '$1', $raw), true);
check('Forgot password: no mailer configured → clear error, nothing sent',
    ($r['status'] ?? null) === false && trim((string)file_get_contents($noMail)) === '', $raw);
unlink($noMail);

[$r] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => '', 'mobile' => '9000000001']]],
]);
check('Forgot password: no email on file → error', $r['status'] === false);

$validResetRow = [
    'id' => 15,
    'code_hash' => hash('sha256', '654321'),
    'attempts' => 0,
    'expires_at' => date('Y-m-d H:i:s', time() + 600),
];
[$r, $q] = run_endpoint('reset_password.php', ['mobile' => '9000000001', 'otp' => '654321', 'new_password' => 'NewPass99'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in']]],
    ['match' => 'FROM tbl_fogshield_email_codes', 'rows' => [$validResetRow]],
]);
$pwUp = find_query($q, 'UPDATE tbl_fogshield_users SET password = CAST');
check('Reset password: valid OTP → bcrypt update, unlocks, revokes all sessions',
    $r['status'] === true && $pwUp && str_starts_with((string)$pwUp['params'][0], '$2y$')
    && find_query($q, 'UPDATE tbl_fogshield_sessions SET revoked = 1'));

[$r, $q] = run_endpoint('reset_password.php', ['mobile' => '9000000001', 'otp' => '000000', 'new_password' => 'NewPass99'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in']]],
    ['match' => 'FROM tbl_fogshield_email_codes', 'rows' => [$validResetRow]],
]);
check('Reset password: wrong OTP rejected, password unchanged',
    $r['status'] === false && find_query($q, 'UPDATE tbl_fogshield_users') === null);

[$r, $q] = run_endpoint('reset_password.php', ['mobile' => '9000000001', 'otp' => '654321', 'new_password' => '12345'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in']]],
    ['match' => 'FROM tbl_fogshield_email_codes', 'rows' => [$validResetRow]],
]);
check('Reset password: under 6 chars → 422, OTP not used, password unchanged',
    $r['status'] === false && ($r['code'] ?? null) === 422
    && find_query($q, 'FROM tbl_fogshield_email_codes') === null
    && find_query($q, 'UPDATE tbl_fogshield_users') === null);

// OTP sending limits (each new code gives 5 fresh tries, so codes are limited).
$resetUserRule = ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]];
$noMail = tempnam(sys_get_temp_dir(), 'fsm');
[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    $resetUserRule,
    ['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 1, 'last_sent' => date('Y-m-d H:i:s', time() - 20)]]],
], ['FS_MAIL_LOG' => $noMail]);
check('Forgot password: second code within 60 s → 429, no new code, no mail',
    $r['status'] === false && ($r['code'] ?? null) === 429
    && find_query($q, 'INSERT INTO tbl_fogshield_email_codes') === null
    && trim((string)file_get_contents($noMail)) === '');

[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    $resetUserRule,
    ['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 5, 'last_sent' => date('Y-m-d H:i:s', time() - 600)]]],
], ['FS_MAIL_LOG' => $noMail]);
check('Forgot password: 5 codes in the last hour → 429, no new code',
    $r['status'] === false && ($r['code'] ?? null) === 429
    && find_query($q, 'INSERT INTO tbl_fogshield_email_codes') === null);

[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    $resetUserRule,
    ['match' => 'COUNT\\(\\*\\) AS ip_count', 'rows' => [['ip_count' => 20]]],
], ['FS_MAIL_LOG' => $noMail, 'REMOTE_ADDR' => '10.1.2.3']);
check('Forgot password: 20 codes from one IP in an hour → 429',
    $r['status'] === false && ($r['code'] ?? null) === 429
    && find_query($q, 'INSERT INTO tbl_fogshield_email_codes') === null);

[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    $resetUserRule,
    ['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 2, 'last_sent' => date('Y-m-d H:i:s', time() - 120)]]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 20]]],
], ['FS_MAIL_LOG' => $noMail]);
$cnt = find_query($q, 'COUNT\\(\\*\\) AS sent_count');
check('Forgot password: under the limits → code sent; count is per purpose + email',
    $r['status'] === true && $cnt && $cnt['params'][0] === 'reset' && $cnt['params'][1] === 'a@x.in');

[$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    $resetUserRule,
    ['match' => 'COUNT\\(\\*\\) AS sent_count', 'fail' => true],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 21]]],
], ['FS_MAIL_LOG' => $noMail]);
check('Forgot password: limit query fails → code still sent (no lock-out)', $r['status'] === true);
unlink($noMail);

[$r, $q] = run_endpoint('signup_email_code.php', ['email' => 'A@X.in', 'mobile' => '9000000009'], [
    ['match' => 'SELECT TOP 1 usr_id FROM tbl_fogshield_users', 'rows' => []],
    ['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 1, 'last_sent' => date('Y-m-d H:i:s', time() - 5)]]],
]);
$cnt = find_query($q, 'COUNT\\(\\*\\) AS sent_count');
check('Signup OTP: second code within 60 s → 429, no new code',
    $r['status'] === false && ($r['code'] ?? null) === 429
    && find_query($q, 'INSERT INTO tbl_fogshield_email_codes') === null
    && $cnt && $cnt['params'][0] === 'signup' && $cnt['params'][1] === 'a@x.in');

// Test-server timings (config keys, here via FOGSHIELD_<KEY> env).
$near = fn($ts, $want) => abs($ts - $want) <= 5;
$otpRun = function (array $env, array $rules = []) use ($resetUserRule) {
    $mailLog = tempnam(sys_get_temp_dir(), 'fsm');
    [$r, $q] = run_endpoint('forgot_password.php', ['mobile' => '9000000001'], array_merge([
        $resetUserRule,
    ], $rules, [
        ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 30]]],
    ]), array_merge(['FS_MAIL_LOG' => $mailLog], $env));
    $mail = json_decode(trim((string)file_get_contents($mailLog)), true);
    unlink($mailLog);
    $ins = find_query($q, 'INSERT INTO tbl_fogshield_email_codes');
    return [$r, $q, $mail, $ins ? strtotime($ins['params'][4]) : null];
};

[$r, , $mail, $exp] = $otpRun([]);
check('OTP timing: live default = 10 min expiry, mail says "10 minutes"',
    $r['status'] === true && $near($exp, time() + 600) && str_contains($mail['body'] ?? '', 'expires in 10 minutes'));

[$r, , $mail, $exp] = $otpRun(['FOGSHIELD_OTP_TTL_SECONDS' => '60']);
check('OTP timing: otp_ttl_seconds=60 → expires in 1 minute (mail says so)',
    $r['status'] === true && $near($exp, time() + 60) && str_contains($mail['body'] ?? '', 'expires in 1 minute.'));

[, , , $exp] = $otpRun(['FOGSHIELD_OTP_TTL_SECONDS' => '5']);
check('OTP timing: expiry below 30 s is raised to 30 s', $near($exp, time() + 30));

[, , , $exp] = $otpRun(['FOGSHIELD_OTP_TTL_SECONDS' => 'abc']);
check('OTP timing: a bad value falls back to the live 10 min', $near($exp, time() + 600));

$recent = [['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 1, 'last_sent' => date('Y-m-d H:i:s', time() - 20)]]]];
[$r] = $otpRun(['FOGSHIELD_OTP_RESEND_WAIT_SECONDS' => '10'], $recent);
check('OTP timing: otp_resend_wait_seconds=10 → a new code 20 s later is allowed', $r['status'] === true);
[$r] = $otpRun(['FOGSHIELD_OTP_RESEND_WAIT_SECONDS' => '30'], $recent);
check('OTP timing: resend wait 30 s → 20 s later is refused with "30 seconds"',
    $r['status'] === false && ($r['code'] ?? null) === 429 && str_contains($r['msg'], 'wait 30 seconds'));

[$r, $q] = $otpRun(['FOGSHIELD_OTP_LIMIT_WINDOW_SECONDS' => '300'],
    [['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 5, 'last_sent' => date('Y-m-d H:i:s', time() - 120)]]]]);
$cnt = find_query($q, 'COUNT\\(\\*\\) AS sent_count');
check('OTP timing: otp_limit_window_seconds=300 → counts the last 5 min, says "try again in 5 minutes"',
    $r['status'] === false && ($r['code'] ?? null) === 429 && str_contains($r['msg'], '5 minutes')
    && $cnt && $near(strtotime($cnt['params'][2]), time() - 300));

[$r] = $otpRun(['FOGSHIELD_OTP_MAX_PER_EMAIL' => '2'],
    [['match' => 'COUNT\\(\\*\\) AS sent_count', 'rows' => [['sent_count' => 2, 'last_sent' => date('Y-m-d H:i:s', time() - 120)]]]]);
check('OTP timing: otp_max_per_email=2 → 3rd code refused', $r['status'] === false && ($r['code'] ?? null) === 429);

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser, ['failed_logins' => 4])]],
], ['FOGSHIELD_LOGIN_LOCK_MINUTES' => '1']);
$lf = find_query($q, 'SET failed_logins = \\?, locked_until = \\?');
check('Login timing: login_lock_minutes=1 → 5th wrong password locks for 1 minute',
    $lf && $lf['params'][0] === 5 && $near(strtotime($lf['params'][1]), time() + 60));

[$r, $q] = run_endpoint('login.php', ['mobile' => '9000000001', 'pass' => 'bad'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [array_merge($hashedUser, ['failed_logins' => 4])]],
]);
$lf = find_query($q, 'SET failed_logins = \\?, locked_until = \\?');
check('Login timing: live default lock stays 15 minutes',
    $lf && $near(strtotime($lf['params'][1]), time() + 900));

echo "vendors: add_vendor / get_vendors / del_vendor\n";

[$r, $q] = run_endpoint('add_vendor.php', ['usr_id' => '999', 'vendor_name' => 'V', 'vendor_email' => 'v@x.in', 'vendor_mobile' => '9111111111', 'vendor_address' => 'Addr'], array_merge($validSessionRules, [
    ['match' => 'UPDATE tbl_fogshield_users', 'affected' => 1],
]), $env7);
$u = find_query($q, 'UPDATE tbl_fogshield_users');
check('Add vendor: stored for auth user (ignores spoofed usr_id) + audited',
    $r['status'] === true && ($r['code'] ?? null) === 200
    && $u && $u['params'] === ['V', 'v@x.in', '9111111111', 'Addr', '7']
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'add_vendor');

[$r] = run_endpoint('add_vendor.php', ['usr_id' => '7', 'vendor_name' => 'V']);
check('Add vendor: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r] = run_endpoint('get_vendors.php', ['usr_id' => '999'], array_merge($validSessionRules, [
    ['match' => 'SELECT vendor_name', 'rows' => [['vendor_name' => 'V', 'vendor_email' => 'v@x.in', 'vendor_mob_no' => '9111111111', 'vendor_address' => 'Addr']]],
]), $env7);
check('Get vendor: {status, code, msg, data, vendor} (FireNex shape)',
    $r['status'] === true && ($r['code'] ?? null) === 200 && $r['vendor']['vendor_mob_no'] === '9111111111' && $r['data']['vendor_mob_no'] === '9111111111');

[$r] = run_endpoint('get_vendors.php', ['usr_id' => '7']);
check('Get vendor: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('del_vendor.php', ['usr_id' => '999'], array_merge($validSessionRules, [
    ['match' => 'SELECT vendor_name FROM tbl_fogshield_users', 'rows' => [['vendor_name' => 'V']]],
    ['match' => 'SET vendor_name = NULL', 'affected' => 1],
]), $env7);
check('Delete vendor: clears the vendor fields + audited',
    $r['status'] === true && ($r['code'] ?? null) === 200 && find_query($q, 'SET vendor_name = NULL')
    && ($au = find_query($q, 'INSERT INTO tbl_fogshield_audit_log')) && $au['params'][2] === 'del_vendor');

[$r] = run_endpoint('del_vendor.php', ['usr_id' => '7']);
check('Delete vendor: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

echo "app_config.php\n";

[$r] = run_endpoint('app_config.php', []);
check('app_config: returns min_version, latest_version, store URLs, no secrets',
    ($r['status'] ?? false) === true
    && ($r['min_version'] ?? '') === '1.0.0'
    && ($r['latest_version'] ?? '') === '2.0.0'
    && str_contains((string)($r['android_url'] ?? ''), 'play.google.com')
    && str_contains((string)($r['ios_url'] ?? ''), 'apps.apple.com')
    && !isset($r['jwt_secret']) && !isset($r['smtp_pass']) && !isset($r['g4_secret']));

[$r] = run_endpoint('app_config.php', [], [], ['FOGSHIELD_MIN_VERSION' => '2.1.0']);
check('app_config: env var overrides min_version', ($r['min_version'] ?? '') === '2.1.0');

echo "notifications: get_notifications / mark_notifications_read / hub_changed\n";

[$r, $q] = run_endpoint('get_notifications.php', ['usr_id' => '999'], array_merge($validSessionRules, [
    ['match' => 'SELECT COUNT\\(\\*\\) AS cnt', 'rows' => [['cnt' => 3]]],
    ['match' => 'FROM tbl_fogshield_notifications', 'rows' => [
        ['id' => 5, 'usr_id' => 7, 'panel_id' => '100124', 'site_name' => 'Lab',
         'title' => 'Alert!', 'body' => "Lab\nEvacuation Triggered", 'event_code' => 'FG1',
         'event_name' => 'Evacuation Triggered', 'category' => 'alarm', 'is_read' => 0,
         'read_at' => null, 'c_on' => '2026-12-14 10:00:00'],
    ]],
]), $env7);
$sel = find_query($q, 'FROM tbl_fogshield_notifications');
check('get_notifications: Bearer overrides posted usr_id, returns unread_count + Fogger wording',
    $r['status'] === true && ($r['code'] ?? null) === 200 && $sel && $sel['params'] === ['7']
    && ($r['unread_count'] ?? null) === 3
    && count($r['notifications'] ?? []) === 1
    && ($r['notifications'][0]['event_name'] ?? '') === 'Fogger triggered'
    && ($r['notifications'][0]['category'] ?? '') === 'alarm');

[$r] = run_endpoint('get_notifications.php', ['usr_id' => '7']);
check('get_notifications: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('mark_notifications_read.php', ['id' => '5', 'usr_id' => '999'], array_merge($validSessionRules, [
    ['match' => 'UPDATE tbl_fogshield_notifications', 'affected' => 1],
]), $env7);
$up = find_query($q, 'UPDATE tbl_fogshield_notifications');
check('mark_notifications_read: single id scoped to auth user',
    $r['status'] === true && ($r['code'] ?? null) === 200 && ($r['updated'] ?? null) === 1
    && $up && $up['params'][1] === 5 && $up['params'][2] === '7');

[$r] = run_endpoint('mark_notifications_read.php', ['id' => '5', 'usr_id' => '7']);
check('mark_notifications_read: missing Bearer token rejected with 401', $r['status'] === false && ($r['code'] ?? null) === 401);

[$r, $q] = run_endpoint('mark_notifications_read.php', ['all' => '1'], array_merge($validSessionRules, [
    ['match' => 'UPDATE tbl_fogshield_notifications', 'affected' => 4],
]), $env7);
$up = find_query($q, 'UPDATE tbl_fogshield_notifications');
check('mark_notifications_read: all unread for user',
    $r['status'] === true && ($r['updated'] ?? null) === 4
    && $up && count($up['params']) === 2 && $up['params'][1] === '7');

$fcmLog = tempnam(sys_get_temp_dir(), 'fsfcm');
[$r] = run_endpoint('add_panel.php', $g4, array_merge($rules3, [
    ['match' => 'SELECT TOP 1 CAST\\(panel_id AS INT\\)', 'rows' => [['panel_id' => 100123]]],
    $insertOk,
    ['match' => 'FROM tbl_fogshield_device_tokens', 'rows' => [['device_token' => 'tok-1']]],
]), array_merge($env3, ['FS_FCM_LOG' => $fcmLog]));
$pushed = json_decode(trim((string)file_get_contents($fcmLog)), true);
unlink($fcmLog);
check('add_panel: emits silent hub_changed FCM push',
    $r['status'] === true && $pushed && ($pushed['customData']['category'] ?? '') === 'hub_changed'
    && ($pushed['customData']['reason'] ?? '') === 'panel_added'
    && ($pushed['title'] ?? 'x') === '' && ($pushed['body'] ?? 'x') === '');

echo "secrets: config only, never in code\n";

// G4 direct calls are checked against g4_secret from config.
$g4body = fn($secret) => json_encode(['secret' => $secret, 'imei' => '861919084418721', 'topic' => 'QlMQTT/861919084418721/a', 'packet' => 'garbage']);
[$r, , $raw] = run_endpoint('mqtt_4gcom_alert.php', [], [], ['FS_RAW_INPUT' => $g4body('wrong')]);
check('G4 direct call: wrong secret → Unauthorized', ($r['msg'] ?? null) === 'Unauthorized', $raw);
[$r, , $raw] = run_endpoint('mqtt_4gcom_alert.php', [], [], ['FS_RAW_INPUT' => $g4body('test-g4-secret')]);
// Accepted = gets past the secret check (then "Panel not found": no DB rows).
check('G4 direct call: secret from config → accepted', ($r['msg'] ?? null) === 'Panel not found', $raw);
[$r, , $raw] = run_endpoint('mqtt_4gcom_alert.php', [], [], ['FS_RAW_INPUT' => $g4body(''), 'FOGSHIELD_CONFIG' => '/nonexistent/config.php']);
check('G4 direct call: no secret configured → Unauthorized (fails closed)', ($r['msg'] ?? null) === 'Unauthorized', $raw);
[$r, , $raw] = run_endpoint('mqtt_4gcom_alert.php', [], [], [
    'FS_RAW_INPUT' => $g4body('env-g4-secret'),
    'FOGSHIELD_CONFIG' => '/nonexistent/config.php',
    'FOGSHIELD_G4_SECRET' => 'env-g4-secret',
]);
check('G4 direct call: FOGSHIELD_G4_SECRET env var works without config.php', ($r['msg'] ?? null) === 'Panel not found', $raw);

// Committed code must carry no credentials: they live in config.php (not in git).
$leaks = [];
foreach (glob(__DIR__ . '/../fogshield/*.php') as $file) {
    if (basename($file) === 'config.php') continue;
    $src = file_get_contents($file);
    if (preg_match('/->Password\s*=\s*[\'"]|fourg_secret_|Basic [A-Za-z0-9+\/]{8,}={0,2}[\'"]/', $src)) $leaks[] = basename($file);
}
check('No password, G4 secret or Basic auth hardcoded in fogshield/*.php', $leaks === [], implode(', ', $leaks));
echo "logs: what is written, and that logs stay private\n";

function fresh_log_dir() {
    $d = sys_get_temp_dir() . '/fs_logcheck_' . uniqid();
    mkdir($d, 0777, true);
    return $d;
}
function read_logs($dir) {
    $all = '';
    $it = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($dir, FilesystemIterator::SKIP_DOTS));
    foreach ($it as $f) if ($f->isFile() && !str_starts_with($f->getFilename(), '.')) $all .= file_get_contents($f->getPathname());
    return $all;
}

$ld = fresh_log_dir();
run_endpoint('mqtt_4gcom_alert.php', [], [], ['FS_RAW_INPUT' => $g4body('test-g4-secret'), 'FOGSHIELD_LOG_DIR' => $ld]);
run_endpoint('mqtt_4gcom_alert.php', [], [], ['FS_RAW_INPUT' => $g4body('test-g4-secret-typo'), 'FOGSHIELD_LOG_DIR' => $ld]);
$logText = read_logs($ld);
check('G4 log: raw body still logged, but the secret is masked',
    str_contains($logText, 'Raw: ') && str_contains($logText, '861919084418721')
    && !str_contains($logText, 'test-g4-secret') && str_contains($logText, '"secret":"***"'), $logText);

$ld = fresh_log_dir();
$ml = tempnam(sys_get_temp_dir(), 'fsm');
run_endpoint('forgot_password.php', ['mobile' => '9000000001'], [
    ['match' => 'FROM tbl_fogshield_users', 'rows' => [['usr_id' => 7, 'email' => 'a@x.in', 'mobile' => '9000000001']]],
    ['match' => 'INSERT INTO tbl_fogshield_email_codes', 'rows' => [['id' => 19]]],
], ['FOGSHIELD_LOG_DIR' => $ld, 'FS_MAIL_LOG' => $ml]);
run_endpoint('forgot_password.php', ['mobile' => '9000000002'], [], ['FOGSHIELD_LOG_DIR' => $ld]);
$sentMail = json_decode(trim((string)file_get_contents($ml)), true);
unlink($ml);
preg_match('/\b(\d{6})\b/', (string)($sentMail['body'] ?? ''), $sentOtpMatch);
$sentOtp = $sentOtpMatch[1] ?? '';
$logText = read_logs($ld);
check('Forgot password: logged (identifier + outcome), OTP never in the log',
    is_dir("$ld/forgot_password") && str_contains($logText, '9000000001') && str_contains($logText, 'Reset OTP email sent')
    && str_contains($logText, '9000000002') && str_contains($logText, 'User not found')
    && $sentOtp !== '' && !str_contains($logText, $sentOtp), $logText);

$ld = fresh_log_dir();
run_endpoint('get_vendors.php', ['usr_id' => '7'], array_merge($validSessionRules, [['match' => 'SELECT vendor_name', 'fail' => true]]), array_merge($env7, ['FOGSHIELD_LOG_DIR' => $ld]));
check('Get vendor: DB error is written to the vendor_get log', str_contains(read_logs($ld), 'ERROR'), read_logs($ld));

// IIS: no folder listing, and logs/, sql/ and the event XML never served.
$wc = @simplexml_load_file(__DIR__ . '/../fogshield/web.config');
$hidden = $wc ? array_map('strval', $wc->xpath('//hiddenSegments/add/@segment')) : [];
check('web.config: valid XML, folder listing off',
    $wc && (string)($wc->xpath('//directoryBrowse/@enabled')[0] ?? '') === 'false');
check('web.config: logs, sql and 4gcom_events.xml hidden from the web',
    !array_diff(['logs', 'sql', '4gcom_events.xml'], $hidden), implode(',', $hidden));

$example = include __DIR__ . '/../fogshield/config.example.php';
check('config.example.php lists every key, all values blank',
    is_array($example) && array_keys($example) === array_keys(include __DIR__ . '/fx/config.test.php')
    && array_filter($example) === []);

echo "\nhealth.php & 14-day log rotation\n";

$ld = fresh_log_dir();
[$r, $q, $raw] = run_endpoint('health.php', [], [
    ['match' => 'SELECT 1 AS ok', 'rows' => [['ok' => 1]]],
], ['FS_METHOD' => 'GET', 'FOGSHIELD_LOG_DIR' => $ld]);
check('health.php GET returns 200 OK with DB up, 14d retention & jwt flag (no secret leak)',
    ($r['status'] ?? null) === true && ($r['code'] ?? null) === 200
    && ($r['data']['service'] ?? null) === 'fogshield'
    && ($r['data']['db'] ?? null) === true
    && ($r['data']['retention_days'] ?? null) === 14
    && ($r['data']['jwt_configured'] ?? null) === true
    && !str_contains($raw, 'test-jwt-secret'), $raw);

[$r, $q, $raw] = run_endpoint('health.php', [], [], ['FS_METHOD' => 'POST', 'FOGSHIELD_LOG_DIR' => $ld]);
check('health.php POST rejected with 405',
    ($r['status'] ?? null) === false && ($r['code'] ?? null) === 405, $raw);

$ld = fresh_log_dir();
[$r, $q, $raw] = run_endpoint('health.php', [], [
    ['match' => 'SELECT 1 AS ok', 'fail' => true],
], ['FS_METHOD' => 'GET', 'FOGSHIELD_LOG_DIR' => $ld]);
check('health.php returns 503 when DB query fails (and logs error cleanly)',
    ($r['status'] ?? null) === false && ($r['code'] ?? null) === 503
    && ($r['data']['db'] ?? null) === false
    && !str_contains($raw, 'fake error')
    && str_contains(read_logs($ld), 'DB probe failed'), $raw);

$rotDir = fresh_log_dir();
$catDir = "$rotDir/rot_test";
mkdir($catDir, 0777, true);
$oldTxt = "$catDir/rot_test_old.txt";
$oldLog = "$catDir/rot_test_old.log";
$recentTxt = "$catDir/rot_test_recent.txt";
file_put_contents($oldTxt, "old\n");
file_put_contents($oldLog, "old log\n");
file_put_contents($recentTxt, "recent\n");
touch($oldTxt, time() - 15 * 86400);
touch($oldLog, time() - 15 * 86400);
touch($recentTxt, time() - 13 * 86400);
putenv("FOGSHIELD_LOG_DIR=$rotDir");
fogshield_log_write('rot_test', "new entry\n");
check('14-day log rotation deletes >=15d .txt/.log files and keeps <=13d files',
    !file_exists($oldTxt) && !file_exists($oldLog) && file_exists($recentTxt));

echo "\n$passes passed, $failures failed\n";
exit($failures === 0 ? 0 : 1);
