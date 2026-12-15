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

if (!function_exists('fogshield_config_int')) {
    /**
     * A whole-number setting from config.php / FOGSHIELD_<KEY>, kept between
     * $min and $max. Missing or not a number → $default. Used for timings a
     * test server can shorten (OTP expiry, resend wait, lockout).
     */
    function fogshield_config_int(string $key, int $default, int $min, int $max): int {
        $raw = trim(fogshield_config($key));
        if ($raw === '' || !preg_match('/^\d+$/', $raw)) return $default;
        return max($min, min($max, (int)$raw));
    }
}

if (!function_exists('fogshield_duration_text')) {
    /** 600 → "10 minutes", 60 → "1 minute", 90 → "90 seconds". */
    function fogshield_duration_text(int $seconds): string {
        if ($seconds >= 60 && $seconds % 60 === 0) {
            $m = intdiv($seconds, 60);
            if ($m % 60 === 0) {
                $h = intdiv($m, 60);
                return $h === 1 ? '1 hour' : "$h hours";
            }
            return $m === 1 ? '1 minute' : "$m minutes";
        }
        return $seconds === 1 ? '1 second' : "$seconds seconds";
    }
}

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
