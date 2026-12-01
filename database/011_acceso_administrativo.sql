SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.usuario_administrativo', N'U') IS NULL
    CREATE TABLE dbo.usuario_administrativo (
        id_usuario int IDENTITY PRIMARY KEY,
        usuario nvarchar(128) NOT NULL,
        usuario_normalizado nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL UNIQUE,
        hash_contrasena nvarchar(512) NOT NULL,
        rol varchar(16) NOT NULL CONSTRAINT CK_usuario_administrativo_rol CHECK (rol = 'Admin'),
        activo bit NOT NULL
    );

IF OBJECT_ID(N'dbo.sesion_administrativa', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.sesion_administrativa (
        id_sesion char(64) NOT NULL PRIMARY KEY,
        id_usuario int NOT NULL REFERENCES dbo.usuario_administrativo(id_usuario),
        ticket varbinary(max) NOT NULL,
        expira_utc datetimeoffset(7) NOT NULL
    );
    CREATE INDEX IX_sesion_usuario ON dbo.sesion_administrativa(id_usuario);
    CREATE INDEX IX_sesion_expira ON dbo.sesion_administrativa(expira_utc);
END;

IF OBJECT_ID(N'dbo.intento_login', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.intento_login (
        clave char(64) NOT NULL PRIMARY KEY,
        inicio_utc datetimeoffset(7) NOT NULL,
        intentos int NOT NULL
    );
    CREATE INDEX IX_intento_login_inicio ON dbo.intento_login(inicio_utc);
END;

IF OBJECT_ID(N'dbo.auditoria_administrativa', N'U') IS NULL
    CREATE TABLE dbo.auditoria_administrativa (
        id_auditoria bigint IDENTITY PRIMARY KEY,
        id_usuario int NOT NULL REFERENCES dbo.usuario_administrativo(id_usuario),
        operacion varchar(32) NOT NULL,
        id_recurso int NOT NULL,
        instante_utc datetimeoffset(7) NOT NULL
    );

IF COL_LENGTH('dbo.persona', 'version_edicion') IS NULL
    ALTER TABLE dbo.persona ADD version_edicion rowversion NOT NULL;

IF COL_LENGTH('dbo.titulacion', 'version_edicion') IS NULL
    ALTER TABLE dbo.titulacion ADD version_edicion rowversion NOT NULL;

IF COL_LENGTH('dbo.revision_duplicado', 'id_usuario_revisor') IS NULL
    ALTER TABLE dbo.revision_duplicado ADD id_usuario_revisor int NULL
        REFERENCES dbo.usuario_administrativo(id_usuario);

EXEC(N'
CREATE OR ALTER TRIGGER dbo.persona_contactos_version ON dbo.persona_telefono
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE p SET nombre = p.nombre
    FROM dbo.persona AS p
    JOIN (
        SELECT id_persona FROM inserted
        UNION
        SELECT id_persona FROM deleted
    ) AS cambios ON cambios.id_persona = p.id_persona;
END;');

COMMIT;
