<?php
// fogshield/email_otp_helper.php — 6-digit email OTP codes (signup + password
// reset) and shared SMTP mail sender. Codes are stored hashed (SHA-256) in
// tbl_fogshield_email_codes and expire after 10 minutes (max 5 attempts).

require_once __DIR__ . '/config_loader.php';
require_once __DIR__ . '/log_helper.php';
require_once __DIR__ . '/auth.php';

// Timings and limits. The defaults are the live values; a TEST server can
// shorten them in its config.php (see config.example.php), e.g. a 60 s
// expiry to check "code expired" without waiting 10 minutes.
define('FOGSHIELD_OTP_TTL_SECONDS', fogshield_config_int('otp_ttl_seconds', 600, 30, 3600));
define('FOGSHIELD_OTP_MAX_ATTEMPTS', 5);
// Sending limits: each new code resets the 5 tries, so codes themselves
// must be limited or the tries mean nothing (and the inbox gets flooded).
define('FOGSHIELD_OTP_RESEND_WAIT_SECONDS', fogshield_config_int('otp_resend_wait_seconds', 60, 0, 600));
define('FOGSHIELD_OTP_LIMIT_WINDOW_SECONDS', fogshield_config_int('otp_limit_window_seconds', 3600, 60, 86400));
define('FOGSHIELD_OTP_MAX_PER_EMAIL_HOUR', fogshield_config_int('otp_max_per_email', 5, 1, 100));
define('FOGSHIELD_OTP_MAX_PER_IP_HOUR', fogshield_config_int('otp_max_per_ip', 20, 1, 1000));
define('FOGSHIELD_PASSWORD_MIN_LENGTH', 6);

function fogshield_ts($value): ?int {
    if ($value instanceof DateTimeInterface) return $value->getTimestamp();
    if ($value === null || $value === '') return null;
    $ts = strtotime((string)$value);
    return $ts === false ? null : $ts;
}

/**
 * Checks the sending limits before a new code is made for (purpose, email).
 * Returns null when a code may be sent, or ['code' => 429, 'msg' => ...].
 * A failed count query lets the code through, so a DB hiccup never locks
 * people out of signup or password reset.
 */
function fogshield_email_code_throttle($con, string $purpose, string $email, ?string $ip = null): ?array {
    $emailNorm = strtolower(trim($email));
    $hourAgo = date('Y-m-d H:i:s', time() - FOGSHIELD_OTP_LIMIT_WINDOW_SECONDS);
    $tryLater = 'Too many codes requested. Please try again in '
        . fogshield_duration_text(FOGSHIELD_OTP_LIMIT_WINDOW_SECONDS) . '.';

    $stmt = sqlsrv_query(
        $con,
        "SELECT COUNT(*) AS sent_count, MAX(c_on) AS last_sent
         FROM tbl_fogshield_email_codes
         WHERE purpose = ? AND LOWER(email) = ? AND c_on >= ?",
        [$purpose, $emailNorm, $hourAgo]
    );
    $row = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
    if ($row) {
        $lastTs = fogshield_ts($row['last_sent'] ?? null);
        if ($lastTs !== null && time() - $lastTs < FOGSHIELD_OTP_RESEND_WAIT_SECONDS) {
            return ['code' => 429, 'msg' => 'Please wait '
                . (FOGSHIELD_OTP_RESEND_WAIT_SECONDS === 60 ? 'a minute' : fogshield_duration_text(FOGSHIELD_OTP_RESEND_WAIT_SECONDS))
                . ' before asking for another code.'];
        }
        if ((int)($row['sent_count'] ?? 0) >= FOGSHIELD_OTP_MAX_PER_EMAIL_HOUR) {
            return ['code' => 429, 'msg' => $tryLater];
        }
    }

    if ($ip !== null && $ip !== '') {
        $stmt = sqlsrv_query(
            $con,
            "SELECT COUNT(*) AS ip_count
             FROM tbl_fogshield_email_codes
             WHERE ip = ? AND c_on >= ?",
            [$ip, $hourAgo]
        );
        $row = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
        if ($row && (int)($row['ip_count'] ?? 0) >= FOGSHIELD_OTP_MAX_PER_IP_HOUR) {
            return ['code' => 429, 'msg' => $tryLater];
        }
    }
    return null;
}

function fogshield_send_mail(string $to, string $subject, string $body): bool {
    if (!class_exists('PHPMailer')) {
        require_once '../../phpmailer/PHPMailerAutoload.php';
    }
    $smtpUser = fogshield_config('smtp_user');
    $smtpPass = fogshield_config('smtp_pass');
    if ($smtpUser === '' || $smtpPass === '') {
        error_log("Mailer Error: smtp_user/smtp_pass missing in fogshield/config.php");
        return false;
    }
    $mail = new PHPMailer(true);
    try {
        $mail->isSMTP();
        $mail->Host       = 'smtp.gmail.com';
        $mail->SMTPAuth   = true;
        $mail->Username   = $smtpUser;
        $mail->Password   = $smtpPass;
        $mail->SMTPSecure = 'tls';
        $mail->Port       = 587;

        $mail->setFrom($smtpUser, 'Securico FogShield');
        $mail->addAddress($to, 'Securico FogShield User');
        $mail->isHTML(false);
        $mail->Subject = $subject;
        $mail->Body    = $body;

        $mail->send();
        return true;
    } catch (Exception $e) {
        error_log("Mailer Error: " . $mail->ErrorInfo);
        return false;
    }
}

function fogshield_mask_email(string $email): string {
    $parts = explode('@', trim($email), 2);
    if (count($parts) !== 2) {
        return '***';
    }
    [$local, $domain] = $parts;
    $keep = strlen($local) <= 2 ? 1 : 2;
    return substr($local, 0, $keep) . '***@' . $domain;
}

/**
 * Generates a 6-digit OTP, invalidates prior unused codes for the same
 * (purpose, email), stores its SHA-256 hash, and returns ['code', 'id'] or null.
 */
function fogshield_create_email_code(
    $con,
    string $purpose,
    string $email,
    ?string $mobile = null,
    ?string $ip = null
): ?array {
    $emailNorm = strtolower(trim($email));
    $code = str_pad((string)random_int(0, 999999), 6, '0', STR_PAD_LEFT);
    $hash = hash('sha256', $code);
    $now = date('Y-m-d H:i:s');
    $expiresAt = date('Y-m-d H:i:s', time() + FOGSHIELD_OTP_TTL_SECONDS);

    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_email_codes SET consumed_at = ?
         WHERE purpose = ? AND LOWER(email) = ? AND consumed_at IS NULL",
        [$now, $purpose, $emailNorm]
    );

    $stmt = sqlsrv_query(
        $con,
        "INSERT INTO tbl_fogshield_email_codes (purpose, email, mobile, code_hash, attempts, expires_at, ip, c_on)
         OUTPUT INSERTED.id
         VALUES (?, ?, ?, ?, 0, ?, ?, ?)",
        [$purpose, $emailNorm, $mobile, $hash, $expiresAt, $ip, $now]
    );
    if ($stmt === false) {
        return null;
    }
    $row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC);
    return [
        'id'   => (int)($row['id'] ?? 0),
        'code' => $code,
    ];
}

function fogshield_consume_email_code($con, int $id): void {
    if ($id <= 0) return;
    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_email_codes SET consumed_at = ? WHERE id = ?",
        [date('Y-m-d H:i:s'), $id]
    );
}

/**
 * Verifies a 6-digit OTP for (purpose, email). Enforces expiry and max 5 tries.
 * Returns ['ok' => true] or ['ok' => false, 'code' => int, 'msg' => string].
 */
function fogshield_verify_email_code($con, string $purpose, string $email, string $code): array {
    $emailNorm = strtolower(trim($email));
    $codeClean = trim($code);
    if ($codeClean === '' || !preg_match('/^\d{6}$/', $codeClean)) {
        return ['ok' => false, 'code' => 422, 'msg' => 'Enter the 6-digit verification code.'];
    }

    $now = date('Y-m-d H:i:s');
    $stmt = sqlsrv_query(
        $con,
        "SELECT TOP 1 id, code_hash, attempts, expires_at
         FROM tbl_fogshield_email_codes
         WHERE purpose = ? AND LOWER(email) = ? AND consumed_at IS NULL
         ORDER BY id DESC",
        [$purpose, $emailNorm]
    );
    $row = $stmt ? sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC) : null;
    if (!$row) {
        return ['ok' => false, 'code' => 400, 'msg' => 'Verification code is invalid or expired.'];
    }

    $expRaw = $row['expires_at'] ?? null;
    $expTs = $expRaw instanceof DateTime ? $expRaw->getTimestamp() : strtotime((string)$expRaw);
    if ($expTs !== false && $expTs < time()) {
        return ['ok' => false, 'code' => 400, 'msg' => 'Verification code has expired. Request a new one.'];
    }

    $attempts = (int)($row['attempts'] ?? 0);
    if ($attempts >= FOGSHIELD_OTP_MAX_ATTEMPTS) {
        return ['ok' => false, 'code' => 429, 'msg' => 'Too many wrong codes. Please request a new one.'];
    }

    $expectedHash = (string)($row['code_hash'] ?? '');
    $actualHash = hash('sha256', $codeClean);
    if (!hash_equals($expectedHash, $actualHash)) {
        $nextAttempts = $attempts + 1;
        sqlsrv_query(
            $con,
            "UPDATE tbl_fogshield_email_codes SET attempts = ? WHERE id = ?",
            [$nextAttempts, (int)$row['id']]
        );
        if ($nextAttempts >= FOGSHIELD_OTP_MAX_ATTEMPTS) {
            return ['ok' => false, 'code' => 429, 'msg' => 'Too many wrong codes. Please request a new one.'];
        }
        return ['ok' => false, 'code' => 400, 'msg' => 'Invalid verification code.'];
    }

    sqlsrv_query(
        $con,
        "UPDATE tbl_fogshield_email_codes SET consumed_at = ? WHERE id = ?",
        [$now, (int)$row['id']]
    );
    return ['ok' => true];
}
