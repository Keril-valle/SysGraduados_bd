-- Referencia agregada de Dirección Académica: Estudio Graduados, hoja
-- GRADUADOS_POR_GRADO. Las celdas vacías aportan cero según el total de su año.
-- La referencia solo cubre los cuatro grados publicados entre 2010 y 2025.
CREATE OR ALTER FUNCTION dbo.conciliacion_graduados(@id_lote int)
RETURNS TABLE
AS RETURN (
    WITH ods AS (
        SELECT a.anio, g.grado, g.cantidad
        FROM (VALUES
            (2010,195,37,30,0),(2011,107,32,72,0),(2012,178,47,71,0),
            (2013,142,55,49,0),(2014,186,70,30,0),(2015,170,81,0,0),
            (2016,206,110,37,0),(2017,202,63,36,0),(2018,232,80,39,0),
            (2019,220,72,29,0),(2020,251,78,54,0),(2021,305,78,32,0),
            (2022,324,108,72,0),(2023,373,90,86,0),(2024,321,94,126,0),
            (2025,291,152,61,5)
        ) a(anio,bachillerato,diplomado,licenciatura,maestria)
        CROSS APPLY (VALUES (N'Bachillerato',a.bachillerato),(N'Diplomado',a.diplomado),
            (N'Licenciatura',a.licenciatura),(N'Maestría',a.maestria)) g(grado,cantidad)
    ), filas AS (
        SELECT s.anio_en_archivo AS anio,
               NULLIF(TRIM(JSON_VALUE(s.datos_originales,'$.DESCRIPCION_GRADO')),N'') AS grado,
               s.estado_validacion, v.id_titulacion
        FROM dbo.stg_titulacion s
        LEFT JOIN dbo.registro_origen r ON r.id_staging=s.id_staging
        LEFT JOIN dbo.estadistica_titulacion_vigente v ON v.id_titulacion=r.id_titulacion
        WHERE s.id_lote=@id_lote
    ), excel AS (
        SELECT anio, grado, COUNT(*) AS leidas,
               COUNT(CASE WHEN estado_validacion=N'rechazada' THEN 1 END) AS rechazadas,
               COUNT(DISTINCT id_titulacion) AS vigentes
        FROM filas GROUP BY anio, grado
    )
    SELECT COALESCE(o.anio,x.anio) AS Anio, COALESCE(o.grado,x.grado,N'Sin registrar') AS Grado,
           ISNULL(x.leidas,0) AS FilasExcel, ISNULL(x.rechazadas,0) AS Rechazadas,
           ISNULL(x.vigentes,0) AS TitulacionesVigentes, o.cantidad AS ReferenciaOds,
           o.cantidad-ISNULL(x.leidas,0) AS DiferenciaOdsExcel
    FROM excel x FULL JOIN ods o ON o.anio=x.anio AND o.grado=x.grado
);
GO
