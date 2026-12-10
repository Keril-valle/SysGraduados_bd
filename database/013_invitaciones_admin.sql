SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.invitacion_administrativa', N'U') IS NULL
    CREATE TABLE dbo.invitacion_administrativa (
        usuario_normalizado nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
        correo nvarchar(128) NOT NULL,
        hash_token binary(32) NOT NULL UNIQUE,
        expira_utc datetimeoffset(7) NOT NULL,
        id_emisor int NOT NULL REFERENCES dbo.usuario_administrativo(id_usuario)
    );

COMMIT;
