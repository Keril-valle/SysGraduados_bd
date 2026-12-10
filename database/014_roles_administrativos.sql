SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.rol_administrativo', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.rol_administrativo (
        id_rol int IDENTITY PRIMARY KEY,
        nombre nvarchar(80) COLLATE Latin1_General_100_CI_AI NOT NULL UNIQUE,
        descripcion nvarchar(240) NOT NULL,
        es_sistema bit NOT NULL,
        permisos tinyint NOT NULL,
        -- 1 Registro, 2 Catálogos, 4 Importación, 8 Administración de accesos.
        CONSTRAINT CK_rol_administrativo_permisos CHECK (
            permisos BETWEEN 1 AND 15 AND (es_sistema=1 OR permisos<8)
        )
    );

    INSERT dbo.rol_administrativo(nombre, descripcion, es_sistema, permisos)
    VALUES (N'Administrador', N'Acceso completo. Puede invitar cuentas y crear roles.', 1, 15),
           (N'Registro', N'Registrar y editar personas y titulaciones.', 1, 1),
           (N'Cat' + NCHAR(225) + N'logos', N'Gestionar carreras, grados y ofertas acad' + NCHAR(233) + N'micas.', 1, 2),
           (N'Importaci' + NCHAR(243) + N'n', N'Cargar Excel, conciliar y revisar incidencias del lote.', 1, 4);

    CREATE TABLE dbo.usuario_rol_administrativo (
        id_usuario int NOT NULL REFERENCES dbo.usuario_administrativo(id_usuario) ON DELETE CASCADE,
        id_rol int NOT NULL REFERENCES dbo.rol_administrativo(id_rol),
        PRIMARY KEY (id_usuario, id_rol)
    );

    CREATE TABLE dbo.invitacion_rol_administrativo (
        usuario_normalizado nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL
            REFERENCES dbo.invitacion_administrativa(usuario_normalizado) ON DELETE CASCADE,
        id_rol int NOT NULL REFERENCES dbo.rol_administrativo(id_rol),
        PRIMARY KEY (usuario_normalizado, id_rol)
    );

    INSERT dbo.invitacion_rol_administrativo(usuario_normalizado,id_rol)
    SELECT i.usuario_normalizado,r.id_rol
    FROM dbo.invitacion_administrativa i
    CROSS JOIN dbo.rol_administrativo r
    WHERE r.es_sistema=1 AND r.permisos=15;

    ALTER TABLE dbo.usuario_administrativo DROP CONSTRAINT CK_usuario_administrativo_rol;
    ALTER TABLE dbo.usuario_administrativo ADD CONSTRAINT CK_usuario_administrativo_rol CHECK (rol IN ('Admin','Operador'));
END;

COMMIT;
