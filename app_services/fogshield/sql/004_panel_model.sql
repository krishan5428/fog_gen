-- FogShield: price-list model per panel (docs/PLAN_PANEL_MODELS.md).
-- Database: SecuricoApp. Run BEFORE uploading the add_panel.php that sends
-- pnl_model (otherwise adding a panel fails: unknown column).
--
-- 1. tbl_panel_fogshield.pnl_model  VARCHAR(30) NULL — e.g. "SEC FSG1A MG4I".
-- 2. panel_name is widened to 100 characters if it is shorter (new names are
--    up to 33 characters, e.g. "FogShield Nexus 7000 cu ft (MG4I)"). The
--    column keeps its type (varchar / nvarchar) and NULL / NOT NULL.
-- Adds and widens only; never drops or changes data. Safe to re-run.
-- Rollback: ALTER TABLE dbo.tbl_panel_fogshield DROP COLUMN pnl_model;

USE SecuricoApp;
GO

IF COL_LENGTH('dbo.tbl_panel_fogshield', 'pnl_model') IS NULL
    ALTER TABLE dbo.tbl_panel_fogshield ADD pnl_model VARCHAR(30) NULL;
GO

DECLARE @type sysname, @chars int, @nullable bit, @sql nvarchar(400);
SELECT @type = ty.name,
       @chars = CASE WHEN ty.name IN ('nvarchar', 'nchar') THEN c.max_length / 2 ELSE c.max_length END,
       @nullable = c.is_nullable
FROM sys.columns c
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('dbo.tbl_panel_fogshield') AND c.name = 'panel_name';

IF @type IN ('varchar', 'nvarchar') AND @chars <> -1 AND @chars < 100
BEGIN
    SET @sql = N'ALTER TABLE dbo.tbl_panel_fogshield ALTER COLUMN panel_name '
             + @type + N'(100) ' + CASE WHEN @nullable = 1 THEN N'NULL' ELSE N'NOT NULL' END;
    EXEC sp_executesql @sql;
END
GO

-- Check (expect 2 rows: panel_name length >= 100 or -1 = max, pnl_model 30).
SELECT c.name AS column_name, ty.name AS type,
       CASE WHEN ty.name IN ('nvarchar', 'nchar') AND c.max_length > 0 THEN c.max_length / 2 ELSE c.max_length END AS chars,
       c.is_nullable
FROM sys.columns c
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('dbo.tbl_panel_fogshield') AND c.name IN ('panel_name', 'pnl_model');
