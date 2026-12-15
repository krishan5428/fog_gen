<?php
// fogshield/config.example.php — template for fogshield/config.php.
// On the server: copy this file to config.php and fill in the values, OR inject
// FOGSHIELD_<UPPER_KEY> environment variables in IIS/FastCGI (env vars always
// override config.php so production secrets need not live in PHP files).
// config.php is gitignored — never commit real values.
//
//   ams_url     AMS (Alarm Monitoring System) URL; every SR1 event is forwarded
//               there. '' → forwarding off. (FOGSHIELD_AMS_URL)
//   ams_auth    full Authorization header value for AMS ('' → no header).
//               (FOGSHIELD_AMS_AUTH)
//   smtp_user   Gmail account OTP/reset mail sends from. (FOGSHIELD_SMTP_USER)
//   smtp_pass   its app password. Blank → email OTP fails. (FOGSHIELD_SMTP_PASS)
//   g4_secret   shared secret the MQTT bridge sends when it calls
//               mqtt_4gcom_alert.php directly. Blank → every direct call is
//               refused (calls through the root router don't need it).
//               (FOGSHIELD_G4_SECRET)
//   jwt_secret  HS256 signing secret for login session JWTs (>= 32 chars).
//               Generate with: php -r "echo bin2hex(random_bytes(32));"
//               (FOGSHIELD_JWT_SECRET)
//   Optional keys also read by app_config.php: min_version, latest_version,
//   android_url, ios_url (overridden by FOGSHIELD_MIN_VERSION etc.).
//
//   Optional timings — TEST SERVER ONLY. Leave them out on the live server;
//   the defaults below are the live values.
//     'otp_ttl_seconds'          => '60',  // code expiry (default 600 = 10 min, 30..3600)
//     'otp_resend_wait_seconds'  => '10',  // wait between codes (default 60, 0..600)
//     'otp_limit_window_seconds' => '300', // window for the code limits (default 3600, 60..86400)
//     'otp_max_per_email'        => '5',   // codes per email per window (default 5)
//     'otp_max_per_ip'           => '20',  // codes per IP per window (default 20)
//     'login_lock_minutes'       => '1',   // lock after 5 wrong passwords (default 15, 1..60)
return [
    'ams_url'    => '',
    'ams_auth'   => '',
    'smtp_user'  => '',
    'smtp_pass'  => '',
    'g4_secret'  => '',
    'jwt_secret' => '',
];
