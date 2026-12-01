IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.titulacion') AND name = N'IX_titulacion_estado_fecha'
)
    CREATE INDEX IX_titulacion_estado_fecha
    ON dbo.titulacion(id_estado, fecha_juramentacion)
    INCLUDE (codigo_titulo, id_persona);
GO
