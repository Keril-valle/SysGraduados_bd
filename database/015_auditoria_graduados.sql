SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.operacion_auditoria', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.operacion_auditoria (
        codigo varchar(40) NOT NULL PRIMARY KEY,
        entidad varchar(24) NOT NULL,
        UNIQUE (codigo, entidad)
    );
END;

INSERT dbo.operacion_auditoria(codigo, entidad)
SELECT v.codigo, v.entidad
FROM (VALUES ('PERSONA_REGISTRADA','persona'), ('PERSONA_CORREGIDA','persona'),
    ('PERSONA_ELIMINADA','persona'), ('TELEFONOS_CORREGIDOS','persona'),
    ('TITULACION_REGISTRADA','titulacion'), ('TITULACION_CORREGIDA','titulacion'),
    ('TITULACION_ANULADA','titulacion'), ('TITULACION_ELIMINADA','titulacion'),
    ('CARRERA_CREADA','carrera'), ('GRADO_CREADO','grado'), ('OFERTA_CREADA','oferta'),
    ('LOTE_SOLICITADO','lote'), ('LOTE_CERRADO','lote'), ('INCIDENCIAS_EXPORTADAS','lote'),
    ('REVISION_ABIERTA','revision'), ('DUPLICADO_AUTORIZADO','revision'), ('DUPLICADO_VINCULADO','revision'),
    ('CUENTA_ACTIVADA','cuenta'), ('CUENTA_ELIMINADA','cuenta'), ('SOLICITUD_ADMIN','solicitud')
) v(codigo, entidad)
WHERE NOT EXISTS (SELECT 1 FROM dbo.operacion_auditoria o WHERE o.codigo = v.codigo);

IF OBJECT_ID(N'dbo.evento_auditoria', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.evento_auditoria (
        id_evento bigint IDENTITY PRIMARY KEY,
        fecha_utc datetimeoffset(7) NOT NULL CONSTRAINT DF_evento_auditoria_fecha DEFAULT SYSUTCDATETIME(),
        actor_ref nvarchar(160) NOT NULL,
        tipo_actor varchar(12) NOT NULL CHECK (tipo_actor IN ('USUARIO','SERVICIO')),
        origen varchar(16) NOT NULL CHECK (origen IN ('WEB','ETL','MANTENIMIENTO')),
        correlacion nvarchar(96) NULL,
        operacion varchar(40) NOT NULL,
        entidad varchar(24) NOT NULL,
        clave_interna nvarchar(64) NULL,
        id_lote int NULL REFERENCES dbo.lote_importacion(id_lote),
        id_revision int NULL REFERENCES dbo.revision_duplicado(id_revision),
        resultado varchar(12) NOT NULL CONSTRAINT DF_evento_auditoria_resultado DEFAULT 'CONFIRMADO'
            CHECK (resultado IN ('CONFIRMADO','DENEGADO','FALLIDO')),
        motivo_codigo varchar(40) NULL,
        antes nvarchar(1000) NULL CHECK (ISJSON(antes, OBJECT) = 1),
        despues nvarchar(1000) NULL CHECK (ISJSON(despues, OBJECT) = 1),
        FOREIGN KEY (operacion, entidad) REFERENCES dbo.operacion_auditoria(codigo, entidad)
    );
    CREATE INDEX IX_evento_auditoria_fecha ON dbo.evento_auditoria(fecha_utc DESC, id_evento DESC);
    CREATE INDEX IX_evento_auditoria_lote ON dbo.evento_auditoria(id_lote, fecha_utc DESC) WHERE id_lote IS NOT NULL;
END;

COMMIT;
GO

CREATE OR ALTER FUNCTION dbo.contexto_auditoria()
RETURNS TABLE AS RETURN
    SELECT COALESCE(CONVERT(nvarchar(160), SESSION_CONTEXT(N'audit_actor')),
                    CONCAT(N'mantenimiento:', ORIGINAL_LOGIN())) AS actor_ref,
           COALESCE(CONVERT(varchar(12), SESSION_CONTEXT(N'audit_tipo')), 'SERVICIO') AS tipo_actor,
           COALESCE(CONVERT(varchar(16), SESSION_CONTEXT(N'audit_origen')), 'MANTENIMIENTO') AS origen,
           CONVERT(nvarchar(96), SESSION_CONTEXT(N'audit_correlacion')) AS correlacion,
           CONVERT(int, SESSION_CONTEXT(N'audit_lote')) AS id_lote,
           CONVERT(int, SESSION_CONTEXT(N'audit_revision')) AS id_revision;
GO

CREATE OR ALTER TRIGGER dbo.evento_auditoria_inmutable ON dbo.evento_auditoria
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 51110, 'La bitacora de auditoria no admite ediciones o borrados.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.evento_auditoria_validar_revision ON dbo.evento_auditoria
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.revision_duplicado r ON r.id_revision=i.id_revision
        LEFT JOIN dbo.stg_titulacion s ON s.id_staging=r.id_staging
        WHERE i.id_lote IS NOT NULL AND (s.id_lote IS NULL OR s.id_lote<>i.id_lote)
    ) THROW 51111, 'La revision no pertenece al lote del evento.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.persona_auditar ON dbo.persona
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.evento_auditoria(actor_ref,tipo_actor,origen,correlacion,id_lote,id_revision,
        operacion,entidad,clave_interna,despues)
    SELECT c.actor_ref,c.tipo_actor,c.origen,c.correlacion,c.id_lote,c.id_revision,
        CASE WHEN d.id_persona IS NULL THEN 'PERSONA_REGISTRADA'
             WHEN i.id_persona IS NULL THEN 'PERSONA_ELIMINADA' ELSE 'PERSONA_CORREGIDA' END,
        'persona',COALESCE(i.id_persona,d.id_persona),
        CASE WHEN i.id_persona IS NOT NULL AND d.id_persona IS NOT NULL
            THEN (SELECT f.campos FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END
    FROM inserted i FULL JOIN deleted d ON d.id_persona=i.id_persona
    CROSS JOIN dbo.contexto_auditoria() c
    CROSS APPLY (SELECT CONCAT_WS(', ',
        IIF(i.tipo_identificacion IS DISTINCT FROM d.tipo_identificacion
          OR i.numero_identificacion IS DISTINCT FROM d.numero_identificacion, N'identificacion', NULL),
        IIF(i.nombre COLLATE Latin1_General_100_BIN2 IS DISTINCT FROM d.nombre
          OR i.primer_apellido COLLATE Latin1_General_100_BIN2 IS DISTINCT FROM d.primer_apellido
          OR i.segundo_apellido COLLATE Latin1_General_100_BIN2 IS DISTINCT FROM d.segundo_apellido, N'nombre', NULL),
        IIF(i.correo_electronico COLLATE Latin1_General_100_BIN2 IS DISTINCT FROM d.correo_electronico, N'correo', NULL),
        IIF(i.carnet IS DISTINCT FROM d.carnet, N'carnet', NULL),
        IIF(i.sexo_registrado IS DISTINCT FROM d.sexo_registrado, N'sexo', NULL),
        IIF(i.codigo_pais IS DISTINCT FROM d.codigo_pais, N'pais', NULL)) AS campos) f
    WHERE i.id_persona IS NULL OR d.id_persona IS NULL OR f.campos <> N'';
END;
GO

CREATE OR ALTER TRIGGER dbo.titulacion_auditar ON dbo.titulacion
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.evento_auditoria(actor_ref,tipo_actor,origen,correlacion,id_lote,id_revision,
        operacion,entidad,clave_interna,antes,despues)
    SELECT c.actor_ref,c.tipo_actor,c.origen,c.correlacion,c.id_lote,c.id_revision,
        CASE WHEN d.id_titulacion IS NULL THEN 'TITULACION_REGISTRADA'
             WHEN i.id_titulacion IS NULL THEN 'TITULACION_ELIMINADA'
             WHEN e.nombre=N'ANULADO' AND i.id_estado<>d.id_estado THEN 'TITULACION_ANULADA'
             ELSE 'TITULACION_CORREGIDA' END,
        'titulacion',COALESCE(i.id_titulacion,d.id_titulacion),
        CASE WHEN d.id_titulacion IS NOT NULL THEN
            (SELECT d.id_persona AS idPersona,d.codigo_titulo AS codigoTitulo,
                d.id_estado AS idEstado,d.fecha_juramentacion AS fechaJuramentacion FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END,
        CASE WHEN i.id_titulacion IS NOT NULL THEN
            (SELECT i.id_persona AS idPersona,i.codigo_titulo AS codigoTitulo,
                i.id_estado AS idEstado,i.fecha_juramentacion AS fechaJuramentacion FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END
    FROM inserted i FULL JOIN deleted d ON d.id_titulacion=i.id_titulacion
    LEFT JOIN dbo.estado_titulacion e ON e.id_estado=i.id_estado
    CROSS JOIN dbo.contexto_auditoria() c
    WHERE i.id_titulacion IS NULL OR d.id_titulacion IS NULL OR i.id_persona<>d.id_persona
       OR i.codigo_titulo<>d.codigo_titulo OR i.id_estado<>d.id_estado
       OR i.fecha_juramentacion<>d.fecha_juramentacion;
END;
GO

CREATE OR ALTER TRIGGER dbo.lote_auditar ON dbo.lote_importacion
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.evento_auditoria(actor_ref,tipo_actor,origen,correlacion,id_lote,
        operacion,entidad,clave_interna,despues)
    SELECT c.actor_ref,c.tipo_actor,c.origen,c.correlacion,i.id_lote,
        IIF(d.id_lote IS NULL,'LOTE_SOLICITADO','LOTE_CERRADO'),'lote',i.id_lote,
        CASE WHEN d.id_lote IS NOT NULL THEN
            (SELECT r.leidas,r.nuevas,r.vinculadas,r.pendientes,r.rechazadas,r.sin_procesar
             FROM dbo.etl_resumen_lote r WHERE r.id_lote=i.id_lote FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END
    FROM inserted i LEFT JOIN deleted d ON d.id_lote=i.id_lote
    CROSS JOIN dbo.contexto_auditoria() c
    WHERE d.id_lote IS NULL OR (i.estado=N'procesado' AND d.estado<>i.estado);
END;
GO

CREATE OR ALTER TRIGGER dbo.revision_auditar ON dbo.revision_duplicado
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.evento_auditoria(actor_ref,tipo_actor,origen,correlacion,id_lote,id_revision,
        operacion,entidad,clave_interna,despues)
    SELECT c.actor_ref,c.tipo_actor,c.origen,c.correlacion,s.id_lote,i.id_revision,
        CASE i.decision WHEN N'crear' THEN 'DUPLICADO_AUTORIZADO'
                        WHEN N'vincular' THEN 'DUPLICADO_VINCULADO' ELSE 'REVISION_ABIERTA' END,
        'revision',i.id_revision,
        CASE WHEN i.id_titulacion_resultado IS NOT NULL THEN
            (SELECT i.id_titulacion_resultado AS idTitulacion FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END
    FROM inserted i LEFT JOIN deleted d ON d.id_revision=i.id_revision
    LEFT JOIN dbo.stg_titulacion s ON s.id_staging=i.id_staging
    CROSS JOIN dbo.contexto_auditoria() c
    WHERE d.id_revision IS NULL OR (i.decision IN (N'crear',N'vincular') AND d.decision IS NULL);
END;
GO

CREATE OR ALTER VIEW dbo.auditoria_consulta
AS
    SELECT e.id_evento,e.fecha_utc,e.actor_ref,COALESCE(u.usuario,e.actor_ref) AS actor,e.tipo_actor,
           e.origen,e.correlacion,e.operacion,e.entidad,e.clave_interna,e.id_lote,e.id_revision,
           e.resultado,e.motivo_codigo,e.antes,e.despues
    FROM dbo.evento_auditoria e
    LEFT JOIN dbo.usuario_administrativo u ON e.tipo_actor='USUARIO'
        AND u.id_usuario=TRY_CONVERT(int,SUBSTRING(e.actor_ref,9,160))
    UNION ALL
    SELECT -a.id_auditoria,a.instante_utc,CONCAT(N'usuario:',a.id_usuario),u.usuario,'USUARIO','WEB',NULL,
           o.codigo,o.entidad,COALESCE(a.codigo_recurso,CONVERT(nvarchar(64),a.id_recurso)),
           NULL,NULL,'CONFIRMADO',NULL,NULL,NULL
    FROM dbo.auditoria_administrativa a
    JOIN dbo.usuario_administrativo u ON u.id_usuario=a.id_usuario
    JOIN (VALUES ('crear_persona','PERSONA_REGISTRADA','persona'),('editar_persona','PERSONA_CORREGIDA','persona'),
           ('crear_titulacion','TITULACION_REGISTRADA','titulacion'),('editar_titulacion','TITULACION_CORREGIDA','titulacion'),
           ('crear_carrera','CARRERA_CREADA','carrera'),('crear_grado','GRADO_CREADO','grado'),
           ('crear_oferta','OFERTA_CREADA','oferta'),('alta_admin_invitacion','CUENTA_ACTIVADA','cuenta')
         ) o(previa,codigo,entidad) ON o.previa=a.operacion;
