<?php
// fogshield/notification_helper.php — server-side notification persistence and
// silent hub_changed sync pushes for FogShield.

require_once __DIR__ . '/log_helper.php';

if (!function_exists('fogshield_save_notification')) {
    /**
     * Persists a notification row in tbl_fogshield_notifications and keeps at
     * most the latest 200 rows per user.
     */
    function fogshield_save_notification(
        $con,
        int $usrId,
        ?string $panelId,
        ?string $siteName,
        string $title,
        string $body,
        ?string $eventCode = null,
        ?string $eventName = null,
        string $category = 'alarm',
        ?string $cOn = null
    ): bool {
        if ($usrId <= 0) {
            return false;
        }
        $now = $cOn ?: date('Y-m-d H:i:s');
        $cleanEventName = $eventName !== null && $eventName !== ''
            ? fogshield_fog_wording($eventName)
            : null;

        $stmt = sqlsrv_query(
            $con,
            "INSERT INTO tbl_fogshield_notifications
             (usr_id, panel_id, site_name, title, body, event_code, event_name, category, is_read, c_on)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?)",
            [
                $usrId,
                $panelId !== '' ? $panelId : null,
                $siteName !== '' ? $siteName : null,
                substr(fogshield_fog_wording($title), 0, 200),
                fogshield_fog_wording($body),
                $eventCode !== null && $eventCode !== '' ? substr($eventCode, 0, 60) : null,
                $cleanEventName !== null ? substr($cleanEventName, 0, 200) : null,
                substr($category !== '' ? $category : 'alarm', 0, 30),
                $now,
            ]
        );
        if ($stmt === false) {
            return false;
        }

        sqlsrv_query(
            $con,
            "DELETE FROM tbl_fogshield_notifications
             WHERE usr_id = ?
               AND id NOT IN (
                   SELECT TOP 200 id
                   FROM tbl_fogshield_notifications
                   WHERE usr_id = ?
                   ORDER BY id DESC
               )",
            [$usrId, $usrId]
        );
        return true;
    }
}

if (!function_exists('fogshield_send_hub_changed')) {
    /**
     * Sends a silent data-only FCM push telling the user's devices to refresh
     * their panel list. Never interrupts the user with an alert banner.
     */
    function fogshield_send_hub_changed($con, int $usrId, string $reason = 'panel_updated', ?string $panelId = null): int {
        if ($usrId <= 0 || !function_exists('sendFCMNotification')) {
            return 0;
        }
        $tokStmt = sqlsrv_query(
            $con,
            "SELECT DISTINCT device_token FROM tbl_fogshield_device_tokens WHERE user_id = ?",
            [$usrId]
        );
        $tokens = [];
        while ($tokStmt && ($row = sqlsrv_fetch_array($tokStmt, SQLSRV_FETCH_ASSOC))) {
            if (!empty($row['device_token'])) {
                $tokens[] = $row['device_token'];
            }
        }
        $tokens = array_values(array_unique($tokens));
        if (empty($tokens)) {
            return 0;
        }

        $res = sendFCMNotification(
            $tokens,
            '',
            '',
            [
                'category' => 'hub_changed',
                'event'    => 'hub_changed',
                'reason'   => $reason,
                'panel_id' => (string)($panelId ?? ''),
                'app'      => 'fogshield',
            ],
            'fogshield'
        );
        foreach ($res['invalid_tokens'] ?? [] as $badToken) {
            sqlsrv_query($con, "DELETE FROM tbl_fogshield_device_tokens WHERE device_token = ?", [$badToken]);
        }
        return (int)($res['sent'] ?? 0);
    }
}
