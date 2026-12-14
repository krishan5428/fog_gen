<?php
// fogshield/config_loader.php — reads fogshield/config.php once per request,
// with FOGSHIELD_<KEY> environment variable overrides (e.g. FOGSHIELD_G4_SECRET,
// FOGSHIELD_JWT_SECRET, FOGSHIELD_SMTP_PASS) taking precedence so production
// servers can inject secrets without storing them in PHP files on disk.
//
// config.php is NOT in git: copy config.example.php to config.php on the
// server and fill it in, or leave it absent and provide FOGSHIELD_* env vars.
// FOGSHIELD_CONFIG, when set, points to another file (tests use
// fogshield_tests/fx/config.test.php).

if (!function_exists('fogshield_config')) {
    function fogshield_config($key = null) {
        static $cfg = null;
        if ($cfg === null) {
            $path = getenv('FOGSHIELD_CONFIG') ?: __DIR__ . '/config.php';
            $loaded = is_file($path) ? (include $path) : [];
            $cfg = is_array($loaded) ? $loaded : [];
        }
        if ($key === null) return $cfg;
        $envKey = 'FOGSHIELD_' . strtoupper((string)$key);
        $envVal = getenv($envKey);
        if ($envVal !== false) {
            return trim((string)$envVal);
        }
        return (string)($cfg[$key] ?? '');
    }
}
