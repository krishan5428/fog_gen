-- FogShield Phase 2: sessions, login lockout, device token session binding,
-- and audit log (mirrors securico_x auth/session architecture on SQL Server).
-- Database: SecuricoApp. Safe to re-run: every step checks first.
-- Run BEFORE deploying fogshield/auth.php, login.php, logout.php, refresh_device_token.php.

USE SecuricoApp;
GO

------------------------------------------------------------------------------
-- 1. tbl_fogshield_users — lockout & login audit columns + password width
------------------------------------------------------------------------------
IF COL_LENGTH('dbo.tbl_fogshield_users', 'failed_logins') IS NULL
    ALTER TABLE dbo.tbl_fogshield_users
        ADD failed_logins INT NOT NULL CONSTRAINT DF_fogshield_users_failed_logins DEFAULT 0;
IF COL_LENGTH('dbo.tbl_fogshield_users', 'locked_until') IS NULL
    ALTER TABLE dbo.tbl_fogshield_users ADD locked_until DATETIME NULL;
IF COL_LENGTH('dbo.tbl_fogshield_users', 'last_login_at') IS NULL
    ALTER TABLE dbo.tbl_fogshield_users ADD last_login_at DATETIME NULL;
GO

IF COL_LENGTH('dbo.tbl_fogshield_users', 'password') < 255
    ALTER TABLE dbo.tbl_fogshield_users ALTER COLUMN password VARCHAR(255) NOT NULL;
GO

------------------------------------------------------------------------------
-- 2. tbl_fogshield_sessions — one row per login (jti hash, expiry, revocation)
------------------------------------------------------------------------------
IF OBJECT_ID('dbo.tbl_fogshield_sessions', 'U') IS NULL
    CREATE TABLE dbo.tbl_fogshield_sessions (
        id           BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbl_fogshield_sessions PRIMARY KEY,
        usr_id       INT          NOT NULL,
        token_hash   CHAR(64)     NOT NULL,
        device_info  VARCHAR(255) NULL,
        ip           VARCHAR(45)  NULL,
        created_at   DATETIME     NOT NULL CONSTRAINT DF_fogshield_sessions_created DEFAULT GETDATE(),
        last_seen_at DATETIME     NULL,
        expires_at   DATETIME     NOT NULL,
        revoked      BIT          NOT NULL CONSTRAINT DF_fogshield_sessions_revoked DEFAULT 0
    );
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbl_fogshield_sessions_token')
    CREATE UNIQUE INDEX UX_tbl_fogshield_sessions_token ON dbo.tbl_fogshield_sessions (token_hash);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_sessions_usr')
    CREATE INDEX IX_tbl_fogshield_sessions_usr ON dbo.tbl_fogshield_sessions (usr_id, revoked);
GO

------------------------------------------------------------------------------
-- 3. tbl_fogshield_device_tokens — bind push tokens to their login session
------------------------------------------------------------------------------
IF COL_LENGTH('dbo.tbl_fogshield_device_tokens', 'session_id') IS NULL
    ALTER TABLE dbo.tbl_fogshield_device_tokens ADD session_id BIGINT NULL;
IF COL_LENGTH('dbo.tbl_fogshield_device_tokens', 'platform') IS NULL
    ALTER TABLE dbo.tbl_fogshield_device_tokens ADD platform VARCHAR(10) NULL;
IF COL_LENGTH('dbo.tbl_fogshield_device_tokens', 'updated_at') IS NULL
    ALTER TABLE dbo.tbl_fogshield_device_tokens ADD updated_at DATETIME NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_device_tokens_session')
    CREATE INDEX IX_tbl_fogshield_device_tokens_session ON dbo.tbl_fogshield_device_tokens (session_id);
GO

------------------------------------------------------------------------------
-- 4. tbl_fogshield_audit_log — immutable security & action trail
------------------------------------------------------------------------------
IF OBJECT_ID('dbo.tbl_fogshield_audit_log', 'U') IS NULL
    CREATE TABLE dbo.tbl_fogshield_audit_log (
        id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbl_fogshield_audit_log PRIMARY KEY,
        usr_id     INT          NULL,
        panel_id   INT          NULL,
        action     VARCHAR(60)  NOT NULL,
        result     VARCHAR(20)  NOT NULL CONSTRAINT DF_fogshield_audit_result DEFAULT 'ok',
        details    NVARCHAR(MAX) NULL,
        ip         VARCHAR(45)  NULL,
        user_agent VARCHAR(255) NULL,
        c_on       DATETIME     NOT NULL CONSTRAINT DF_fogshield_audit_c_on DEFAULT GETDATE()
    );
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_audit_panel')
    CREATE INDEX IX_tbl_fogshield_audit_panel ON dbo.tbl_fogshield_audit_log (panel_id, c_on);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_audit_user')
    CREATE INDEX IX_tbl_fogshield_audit_user  ON dbo.tbl_fogshield_audit_log (usr_id, c_on);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_audit_action')
    CREATE INDEX IX_tbl_fogshield_audit_action ON dbo.tbl_fogshield_audit_log (action, c_on);
GO

-- Check: sessions, audit log, lockout columns and token session binding exist.
SELECT t.name AS table_name, c.name AS column_name
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE (t.name = 'tbl_fogshield_users'         AND c.name IN ('failed_logins', 'locked_until', 'last_login_at'))
   OR (t.name = 'tbl_fogshield_sessions'      AND c.name IN ('id', 'usr_id', 'token_hash', 'expires_at', 'revoked'))
   OR (t.name = 'tbl_fogshield_device_tokens' AND c.name IN ('session_id', 'platform', 'updated_at'))
   OR (t.name = 'tbl_fogshield_audit_log'     AND c.name IN ('id', 'usr_id', 'action', 'result', 'c_on'))
ORDER BY t.name, c.name;
