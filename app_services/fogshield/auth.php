<?php
// fogshield/auth.php — HS256 JWT + DB-backed session verification, password
// hashing/migration, login lockout, and audit trail.
// Replaces the broken root common/jwt.php for all fogshield/ endpoints.

require_once __DIR__ . '/config_loader.php';
require_once __DIR__ . '/log_helper.php';

define('FOGSHIELD_TOKEN_DAYS', 30);
define('FOGSHIELD_MAX_FAILED_LOGINS', 5);
define('FOGSHIELD_IP_MAX_FAILED_LOGINS', 4);
// Live 15; a test server can shorten it (config 'login_lock_minutes').
define('FOGSHIELD_LOCK_MINUTES', fogshield_config_int('login_lock_minutes', 15, 1, 60));

function fogshield_b64url_encode(string $data): string {
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function fogshield_b64url_decode(string $data) {
    $pad = strlen($data) % 4;
    if ($pad) {
        $data .= str_repeat('=', 4 - $pad);
    }
    return base64_decode(strtr($data, '-_', '+/'), true);
}

function fogshield_jwt_secret(): string {
    $env = getenv('FOGSHIELD_JWT_SECRET');
    $secret = ($env !== false && $env !== '') ? (string)$env : fogshield_config('jwt_secret');
    return trim($secret);
}

function fogshield_jwt_encode(array $payload): string {
    $secret = fogshield_jwt_secret();
    if (strlen($secret) < 32) {
        throw new RuntimeException('jwt_secret is missing or shorter than 32 characters');
    }
    $head = fogshield_b64url_encode(json_encode(['alg' => 'HS256', 'typ' => 'JWT']));
    $body = fogshield_b64url_encode(json_encode($payload));
    $sig  = fogshield_b64url_encode(hash_hmac('sha256', "$head.$body", $secret, true));
    return "$head.$body.$sig";
}

/**
 * Verifies HS256 signature + expiry + required claims (sub, jti, exp).
 * Returns decoded payload array or null.
 */
function fogshield_jwt_decode_verified(string $token): ?array {
    $secret = fogshield_jwt_secret();
    if (strlen($secret) < 32) {
        return null;
    }
    $parts = explode('.', $token);
    if (count($parts) !== 3) {
        return null;
    }
    [$head, $body, $sig] = $parts;
    $headerRaw = fogshield_b64url_decode($head);
    $header = is_string($headerRaw) ? json_decode($headerRaw, true) : null;
    if (!is_array($header) || ($header['alg'] ?? '') !== 'HS256') {
        return null;
    }
    $expected = fogshield_b64url_encode(hash_hmac('sha256', "$head.$body", $secret, true));
    if (!hash_equals($expected, $sig)) {
        return null;
    }
    $payloadRaw = fogshield_b64url_decode($body);
    $payload = is_string($payloadRaw) ? json_decode($payloadRaw, true) : null;
    if (!is_array($payload) || !isset($payload['sub'], $payload['jti'], $payload['exp'])) {
        return null;
    }
    if ((int)$payload['exp'] < time()) {
        return null;
    }
    return $payload;
}

/**
 * Normalizes a mobile number: digits only; Indian 12-digit 91[6-9]... and
 * 11-digit 0... become 10 digits. Returns null if not 10-15 digits.
 */
function fogshield_normalize_mobile(?string $mobile): ?string {
    if ($mobile === null) {
        return null;
    }
    $digits = (string)preg_replace('/\D+/', '', $mobile);
    if (strlen($digits) === 12 && substr($digits, 0, 2) === '91' && preg_match('/^91[6-9]/', $digits)) {
        $digits = substr($digits, 2);
    } elseif (strlen($digits) === 11 && $digits[0] === '0') {
        $digits = substr($digits, 1);
    }
    return (strlen($digits) >= 10 && strlen($digits) <= 15) ? $digits : null;
}

function fogshield_password_store(string $password): string {
    return password_hash($password, PASSWORD_DEFAULT);
}

function fogshield_password_is_hashed(string $stored): bool {
    return !empty(password_get_info($stored)['algo']);
}

/**
 * Checks $password against $stored. Supports both bcrypt/argon hashes and
 * legacy plaintext rows during the transition period.
 */
function fogshield_password_check(?string $stored, ?string $password): bool {
    if ($stored === null || $stored === '' || $password === null || $password === '') {
        return false;
    }
    if (fogshield_password_is_hashed($stored)) {
        return password_verify($password, $stored);
    }
    return hash_equals($stored, $password);
}

/**
 * Transparently upgrades legacy plaintext passwords or outdated hashes to
 * PASSWORD_DEFAULT on a successful login.
 */
function fogshield_password_upgrade($con, int $usrId, string $stored, string $password): bool {
    if (!fogshield_password_is_hashed($stored) || password_needs_rehash($stored, PASSWORD_DEFAULT)) {
        $stmt = sqlsrv_query(
            $con,
            "UPDATE tbl_fogshield_users SET password = CAST(? AS VARCHAR(255)) WHERE usr_id = ?",
            [fogshield_password_store($password), $usrId]
        );
        return $stmt !== false;
    }
    return false;
}

function fogshield_client_ip(): ?string {
    $xff = $_SERVER['HTTP_X_FORWARDED_FOR'] ?? '';
    if ($xff !== '') {
        $first = trim(explode(',', $xff)[0]);
        if ($first !== '') return substr($first, 0, 45);
    }
    $remote = $_SERVER['REMOTE_ADDR'] ?? '';
    return $remote !== '' ? substr($remote, 0, 45) : null;
}

function fogshield_auth_header(): ?string {
    foreach (['HTTP_AUTHORIZATION', 'REDIRECT_HTTP_AUTHORIZATION'] as $k) {
        if (!empty($_SERVER[$k])) {
            return trim((string)$_SERVER[$k]);
        }
    }
    if (function_exists('getallheaders')) {
        foreach (getallheaders() as $k => $v) {
            if (strcasecmp((string)$k, 'Authorization') === 0 && trim((string)$v) !== '') {
                return trim((string)$v);
            }
        }
    }
    return null;
}

function fogshield_current_token(): ?string {
    $h = fogshield_auth_header();
    if ($h === null || $h === '') {
        return null;
    }
    return stripos($h, 'Bearer ') === 0 ? trim(substr($h, 7)) : $h;
}

/**
 * Creates a DB session row and returns ['token', 'expires_at', 'session_id'].
 */
function fogshield_issue_session($con, array $user, ?string $deviceInfo = null, ?string $ip = null): array {
    if (strlen(fogshield_jwt_secret()) < 32) {
        throw new RuntimeException('jwt_secret is missing or shorter than 32 characters');
    }

    $jti = bin2hex(random_bytes(16));
    $exp = time() + FOGSHIELD_TOKEN_DAYS * 86400;
    $expiresAt = date('Y-m-d H:i:s', $exp);
    $usrId = (int)$user['usr_id'];
    $devInfoClean = ($deviceInfo !== null && $deviceInfo !== '') ? substr($deviceInfo, 0, 255) : null;

    $stmt = sqlsrv_query(
        $con,
        "INSERT INTO tbl_fogshield_sessions (usr_id, token_hash, device_info, ip, expires_at, revoked)
         OUTPUT INSERTED.id
         VALUES (?, ?, ?, ?, ?, 0)",
        [$usrId, hash('sha256', $jti), $devInfoClean, $ip, $expiresAt]
    );
    $sessionId = 0;
    if ($stmt && ($row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC))) {
        $sessionId = (int)($row['id'] ?? 0);
    }
    // No session row → every request with this token would get 401, so the
    // app would bounce straight back to Login. Fail the login instead.
    if ($sessionId <= 0) {
        throw new RuntimeException('Could not create login session');
    }

    $token = fogshield_jwt_encode([
        'sub' => $usrId,
        'jti' => $jti,
        'iat' => time(),
        'exp' => $exp,
    ]);

    return [
        'token'      => $token,
        'expires_at' => $expiresAt,
        'session_id' => $sessionId,
    ];
}

function fogshield_public_user(array $user): array {
    unset($user['password'], $user['failed_logins'], $user['locked_until']);
    foreach ($user as $k => $v) {
        if ($v instanceof DateTime) {
            $user[$k] = $v->format('Y-m-d H:i:s');
        } elseif ($v === null) {
            $user[$k] = '';
        }
    }
    return $user;
}

/**
 * Validates a JWT against signature, expiry, tbl_fogshield_sessions, and active user.
 * Returns ['user' => array, 'session_id' => int] or ['error' => string].
 */
function fogshield_auth_check_token($con, ?string $token): array {
    if ($token === null || $token === '') {
        return ['error' => 'Please log in'];
    }
    $payload = fogshield_jwt_decode_verified($token);
    if ($payload === null) {
        return ['error' => 'Your session has expired, please log in again'];
    }

    $now = date('Y-m-d H:i:s');
    $tokenHash = hash('sha256', (string)$payload['jti']);
    $sStmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 id, usr_id FROM tbl_fogshield_sessions
         WHERE token_hash = ? AND revoked = 0 AND expires_at > ?",
        [$tokenHash, $now]
    );
    $session = $sStmt ? sqlsrv_fetch_array($sStmt, SQLSRV_FETCH_ASSOC) : null;
    if (!$session || (int)$session['usr_id'] !== (int)$payload['sub']) {
        return ['error' => 'Your session has expired, please log in again'];
    }

    $uStmt = sqlsrv_query(
        $con,
        "SELECT usr_id, name, email, mobile, status, dev_info, enrolled_on, c_on, vendor_name
         FROM tbl_fogshield_users
         WHERE usr_id = ? AND status = 'ACTIVE'",
        [(int)$payload['sub']]
    );
    $user = $uStmt ? sqlsrv_fetch_array($uStmt, SQLSRV_FETCH_ASSOC) : null;
    if (!$user) {
        return ['error' => 'This account is not active'];
    }

    return ['user' => $user, 'session_id' => (int)$session['id']];
}

function fogshield_current_session_id(): ?int {
    return $GLOBALS['FOGSHIELD_AUTH_SESSION_ID'] ?? null;
}

/**
 * Verifies Authorization: Bearer <token>.
 * - When a token is sent and invalid/expired/revoked: exits with {status:false, code:401}.
 * - When no token is sent and $strict is true: exits with {status:false, code:401}.
 * - When no token is sent and $strict is false (Phase 2-3 transitional mode): returns null.
 */
function requireUser($con, bool $strict = true): ?array {
    $token = fogshield_current_token();
    if ($token === null) {
        if (!$strict) {
            return null;
        }
        echo json_encode(['status' => false, 'code' => 401, 'msg' => 'Please log in', 'data' => null]);
        if ($con) sqlsrv_close($con);
        exit;
    }

    $check = fogshield_auth_check_token($con, $token);
    if (isset($check['error'])) {
        echo json_encode(['status' => false, 'code' => 401, 'msg' => $check['error'], 'data' => null]);
        if ($con) sqlsrv_close($con);
        exit;
    }

    $GLOBALS['FOGSHIELD_AUTH_SESSION_ID'] = $check['session_id'];
    $now = date('Y-m-d H:i:s');
    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_sessions SET last_seen_at = ?
         WHERE id = ? AND (last_seen_at IS NULL OR DATEDIFF(minute, last_seen_at, ?) >= 5)",
        [$now, $check['session_id'], $now]
    );

    return fogshield_public_user($check['user']);
}

/**
 * Resolves the acting user ID from the verified Bearer JWT ($strict = true by
 * default in Phase 4.1). Only falls back to $_POST[$postKey] when a caller
 * explicitly passes $strict = false.
 */
function fogshield_resolve_user_id($con, string $postKey = 'usr_id', bool $strict = true): string {
    $authUser = requireUser($con, $strict);
    if ($authUser !== null) {
        return (string)$authUser['usr_id'];
    }
    return trim((string)($_POST[$postKey] ?? ''));
}

function fogshield_device_token_live_sql(string $alias = 't'): string {
    return "($alias.session_id IS NULL OR EXISTS (
        SELECT 1 FROM tbl_fogshield_sessions s_live
        WHERE s_live.id = $alias.session_id AND s_live.revoked = 0
    ))";
}

function fogshield_revoke_session($con, int $sessionId): void {
    sqlsrv_query($con, "UPDATE tbl_fogshield_sessions SET revoked = 1 WHERE id = ?", [$sessionId]);
    sqlsrv_query($con, "DELETE FROM tbl_fogshield_device_tokens WHERE session_id = ?", [$sessionId]);
}

function fogshield_revoke_all_sessions($con, int $usrId, ?int $exceptSessionId = null): void {
    if ($exceptSessionId !== null) {
        sqlsrv_query(
            $con,
            "UPDATE tbl_fogshield_sessions SET revoked = 1 WHERE usr_id = ? AND revoked = 0 AND id <> ?",
            [$usrId, $exceptSessionId]
        );
        sqlsrv_query(
            $con,
            "DELETE FROM tbl_fogshield_device_tokens WHERE user_id = ? AND (session_id IS NULL OR session_id <> ?)",
            [$usrId, $exceptSessionId]
        );
    } else {
        sqlsrv_query(
            $con,
            "UPDATE tbl_fogshield_sessions SET revoked = 1 WHERE usr_id = ? AND revoked = 0",
            [$usrId]
        );
        sqlsrv_query($con, "DELETE FROM tbl_fogshield_device_tokens WHERE user_id = ?", [$usrId]);
    }
}

/**
 * Stores or updates a device FCM token bound to a session.
 * When $mayMove is false (refresh_device_token), refuses to steal a token held by
 * another user's live session.
 */
function fogshield_save_session_device_token(
    $con,
    int $usrId,
    ?string $token,
    ?int $sessionId = null,
    ?string $platform = null,
    ?string $oldToken = null,
    bool $mayMove = true
): bool {
    $token = $token !== null ? trim($token) : '';
    if ($token === '' || strlen($token) > 512) {
        return false;
    }

    $platformClean = in_array(strtolower((string)$platform), ['android', 'ios'], true)
        ? strtolower((string)$platform)
        : null;

    if (!$mayMove) {
        $held = sqlsrv_query(
            $con,
            "SELECT TOP 1 1 AS found FROM tbl_fogshield_device_tokens t
             WHERE t.device_token = ? AND t.user_id <> ? AND " . fogshield_device_token_live_sql('t'),
            [$token, $usrId]
        );
        if ($held && sqlsrv_has_rows($held)) {
            return false;
        }
    } else {
        sqlsrv_query(
            $con,
            "DELETE FROM tbl_fogshield_device_tokens WHERE device_token = ? AND user_id <> ?",
            [$token, $usrId]
        );
    }

    $up = sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_device_tokens
         SET session_id = COALESCE(?, session_id),
             platform = COALESCE(?, platform),
             updated_at = GETDATE()
         WHERE user_id = ? AND device_token = ?",
        [$sessionId, $platformClean, $usrId, $token]
    );

    if ($up === false) {
        return false;
    }

    if ((int)sqlsrv_rows_affected($up) === 0) {
        $ins = sqlsrv_query(
            $con,
            "INSERT INTO tbl_fogshield_device_tokens (user_id, session_id, device_token, platform, c_on, updated_at)
             VALUES (?, ?, ?, ?, GETDATE(), GETDATE())",
            [$usrId, $sessionId, $token, $platformClean]
        );
        if ($ins === false) {
            return false;
        }
    }

    if ($oldToken !== null && $oldToken !== '' && $oldToken !== $token) {
        sqlsrv_query(
            $con,
            "DELETE FROM tbl_fogshield_device_tokens WHERE device_token = ? AND user_id = ?",
            [$oldToken, $usrId]
        );
    }

    return true;
}

function fogshield_login_lock_seconds(array $user): int {
    $lockedUntil = $user['locked_until'] ?? null;
    if ($lockedUntil instanceof DateTime) {
        $ts = $lockedUntil->getTimestamp();
    } elseif (!empty($lockedUntil)) {
        $ts = strtotime((string)$lockedUntil);
    } else {
        return 0;
    }
    return ($ts !== false && $ts > time()) ? ($ts - time()) : 0;
}

function fogshield_login_failed($con, array $user): void {
    $prevCount = (int)($user['failed_logins'] ?? 0);
    // An earlier lock has run out: start a fresh 5-try window, otherwise the
    // very next wrong password would lock the account again.
    if ($prevCount >= FOGSHIELD_MAX_FAILED_LOGINS && fogshield_login_lock_seconds($user) === 0) {
        $prevCount = 0;
    }
    $newCount = $prevCount + 1;
    $lockedUntil = $newCount >= FOGSHIELD_MAX_FAILED_LOGINS
        ? date('Y-m-d H:i:s', time() + FOGSHIELD_LOCK_MINUTES * 60)
        : null;
    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_users SET failed_logins = ?, locked_until = ? WHERE usr_id = ?",
        [$newCount, $lockedUntil, (int)$user['usr_id']]
    );
}

function fogshield_login_succeeded($con, int $usrId): void {
    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_users SET failed_logins = 0, locked_until = NULL, last_login_at = ? WHERE usr_id = ?",
        [date('Y-m-d H:i:s'), $usrId]
    );
}

/**
 * Checks per-IP failed login attempts within FOGSHIELD_LOCK_MINUTES so an
 * attacker cannot lock another user's account just by knowing their mobile.
 * Returns remaining lock seconds (> 0) if blocked, or 0 if allowed.
 */
function fogshield_ip_login_lock_seconds($con, ?string $ip): int {
    if ($ip === null || $ip === '') {
        return 0;
    }
    $windowSeconds = FOGSHIELD_LOCK_MINUTES * 60;
    $cutoff = date('Y-m-d H:i:s', time() - $windowSeconds);
    $stmt = sqlsrv_query(
        $con,
        "SELECT COUNT(*) AS cnt, MIN(c_on) AS oldest_at
         FROM tbl_fogshield_audit_log
         WHERE action = 'login' AND result = 'failed' AND ip = ? AND c_on >= ?",
        [$ip, $cutoff]
    );
    $row = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
    $cnt = (int)($row['cnt'] ?? 0);
    if ($cnt < FOGSHIELD_IP_MAX_FAILED_LOGINS) {
        return 0;
    }
    $oldest = $row['oldest_at'] ?? null;
    $oldestTs = $oldest instanceof DateTimeInterface
        ? $oldest->getTimestamp()
        : (!empty($oldest) ? strtotime((string)$oldest) : false);
    if ($oldestTs === false) {
        return $windowSeconds;
    }
    $remaining = ($oldestTs + $windowSeconds) - time();
    return $remaining > 0 ? $remaining : 60;
}

/**
 * Daily cleanup of expired or revoked rows in tbl_fogshield_sessions (and
 * their orphaned device tokens, plus stale email OTP rows). Throttled to
 * once per calendar day unless $force is true.
 */
function fogshield_cleanup_sessions($con, bool $force = false): void {
    $root = fogshield_log_root();
    $sentinel = $root . '/.last_session_cleanup';
    if (!$force && is_file($sentinel) && date('Y-m-d', (int)filemtime($sentinel)) === date('Y-m-d')) {
        return;
    }
    if (!is_dir($root)) {
        @mkdir($root, 0777, true);
    }
    @touch($sentinel);

    $now = date('Y-m-d H:i:s');
    sqlsrv_query(
        $con,
        "DELETE FROM tbl_fogshield_device_tokens
         WHERE session_id IS NOT NULL
           AND session_id IN (SELECT id FROM tbl_fogshield_sessions WHERE expires_at < ? OR revoked = 1)",
        [$now]
    );
    sqlsrv_query(
        $con,
        "DELETE FROM tbl_fogshield_sessions WHERE expires_at < ? OR revoked = 1",
        [$now]
    );

    $otpCutoff = date('Y-m-d H:i:s', time() - 86400);
    sqlsrv_query(
        $con,
        "DELETE FROM tbl_fogshield_email_codes
         WHERE expires_at < ? OR (consumed_at IS NOT NULL AND consumed_at < ?)",
        [$otpCutoff, $otpCutoff]
    );
}

function fogshield_audit($con, ?int $usrId, ?int $panelId, string $action, string $result = 'ok', array $details = []): void {
    $detailsJson = !empty($details) ? json_encode($details, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES) : null;
    $ua = isset($_SERVER['HTTP_USER_AGENT']) ? substr((string)$_SERVER['HTTP_USER_AGENT'], 0, 255) : null;
    sqlsrv_query(
        $con,
        "INSERT INTO tbl_fogshield_audit_log (usr_id, panel_id, action, result, details, ip, user_agent, c_on)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        [$usrId, $panelId, substr($action, 0, 60), substr($result, 0, 20), $detailsJson, fogshield_client_ip(), $ua, date('Y-m-d H:i:s')]
    );
}
