-- FogShield Phase 4.2: persistent server-side notification inbox.
-- Database: SecuricoApp. Safe to re-run: every step checks first.

USE SecuricoApp;
GO

IF OBJECT_ID('dbo.tbl_fogshield_notifications', 'U') IS NULL
    CREATE TABLE dbo.tbl_fogshield_notifications (
        id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbl_fogshield_notifications PRIMARY KEY,
        usr_id     INT          NOT NULL,
        panel_id   VARCHAR(20)  NULL,
        site_name  VARCHAR(150) NULL,
        title      VARCHAR(200) NOT NULL,
        body       NVARCHAR(MAX) NOT NULL,
        event_code VARCHAR(60)  NULL,
        event_name VARCHAR(200) NULL,
        category   VARCHAR(30)  NOT NULL CONSTRAINT DF_fogshield_notif_category DEFAULT 'alarm',
        is_read    BIT          NOT NULL CONSTRAINT DF_fogshield_notif_is_read DEFAULT 0,
        read_at    DATETIME     NULL,
        c_on       DATETIME     NOT NULL CONSTRAINT DF_fogshield_notif_c_on DEFAULT GETDATE()
    );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_notifications_usr_read')
    CREATE INDEX IX_tbl_fogshield_notifications_usr_read
        ON dbo.tbl_fogshield_notifications (usr_id, is_read, id DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbl_fogshield_notifications_panel')
    CREATE INDEX IX_tbl_fogshield_notifications_panel
        ON dbo.tbl_fogshield_notifications (panel_id, usr_id);
GO

SELECT t.name AS table_name, c.name AS column_name
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.name = 'tbl_fogshield_notifications'
ORDER BY c.column_id;
