SET XACT_ABORT ON;
BEGIN TRANSACTION;
INSERT dbo.estado_titulacion(nombre)
SELECT v.nombre FROM (VALUES(N'VIGENTE'),(N'PENDIENTE'),(N'RECHAZADO'),(N'ANULADO')) v(nombre)
WHERE NOT EXISTS (SELECT 1 FROM dbo.estado_titulacion e WHERE e.nombre=v.nombre);
COMMIT;
