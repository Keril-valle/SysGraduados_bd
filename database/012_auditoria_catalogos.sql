SET XACT_ABORT ON;

IF COL_LENGTH(N'dbo.auditoria_administrativa', N'codigo_recurso') IS NULL
    ALTER TABLE dbo.auditoria_administrativa ADD codigo_recurso nvarchar(64) NULL;
