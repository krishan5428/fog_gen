<?php
// fogshield/app_config.php — Phase 4.0: public app version & store URL config.
// Never requires authentication; returns non-sensitive client config only.

ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

require_once __DIR__ . '/config_loader.php';
header('Content-Type: application/json');

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method !== 'GET' && $method !== 'POST') {
    echo json_encode([
        'status' => false,
        'code'   => 405,
        'msg'    => 'Method not allowed.',
    ]);
    exit;
}

function fs_cfg_value($envKey, $cfgKey, $default) {
    $env = getenv($envKey);
    if ($env !== false && trim((string)$env) !== '') {
        return trim((string)$env);
    }
    $val = trim((string)fogshield_config($cfgKey));
    return $val !== '' ? $val : $default;
}

$minVersion    = fs_cfg_value('FOGSHIELD_MIN_VERSION', 'min_version', '1.0.0');
$latestVersion = fs_cfg_value('FOGSHIELD_LATEST_VERSION', 'latest_version', '2.0.0');
$androidUrl    = fs_cfg_value(
    'FOGSHIELD_ANDROID_URL',
    'android_url',
    'https://play.google.com/store/apps/details?id=com.securico.fog_gen_new'
);
$iosUrl        = fs_cfg_value(
    'FOGSHIELD_IOS_URL',
    'ios_url',
    'https://apps.apple.com/app/fogshield'
);

echo json_encode([
    'status'           => true,
    'min_version'      => $minVersion,
    'latest_version'   => $latestVersion,
    'android_url'      => $androidUrl,
    'ios_url'          => $iosUrl,
    'force_update_msg' => 'A newer version of FogSHIELD is required to continue.',
]);
