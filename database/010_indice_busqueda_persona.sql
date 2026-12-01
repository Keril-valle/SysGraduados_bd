IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.persona') AND name = N'IX_persona_numero_identificacion'
)
    CREATE INDEX IX_persona_numero_identificacion ON dbo.persona (numero_identificacion);
GO
