-- FogShield Phase 3: email OTP verification codes for signup and password reset.
-- Database: SecuricoApp. Safe to re-run: every step checks first.

USE SecuricoApp;
GO

IF OBJECT_ID('dbo.tbl_fogshield_email_codes', 'U') IS NULL
    CREATE TABLE dbo.tbl_fogshield_email_codes (
        id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbl_fogshield_email_codes PRIMARY KEY,
        purpose     VARCHAR(20)  NOT NULL,
        email       VARCHAR(150) NOT NULL,
        mobile      VARCHAR(30)  NULL,
        code_hash   CHAR(64)     NOT NULL,
        attempts    INT          NOT NULL CONSTRAINT DF_fogshield_email_codes_attempts DEFAULT 0,
        expires_at  DATETIME     NOT NULL,
        consumed_at DATETIME     NULL,
        ip          VARCHAR(45)  NULL,
        c_on        DATETIME     NOT NULL CONSTRAINT DF_fogshield_email_codes_c_on DEFAULT GETDATE()
    );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_email_codes_lookup')
    CREATE INDEX IX_tbl_fogshield_email_codes_lookup
        ON dbo.tbl_fogshield_email_codes (purpose, email, consumed_at, expires_at);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_email_codes_mobile')
    CREATE INDEX IX_tbl_fogshield_email_codes_mobile
        ON dbo.tbl_fogshield_email_codes (purpose, mobile, c_on);
GO

SELECT t.name AS table_name, c.name AS column_name
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.name = 'tbl_fogshield_email_codes'
ORDER BY c.column_id;
