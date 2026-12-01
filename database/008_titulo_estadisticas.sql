CREATE OR ALTER VIEW dbo.estadistica_titulacion_vigente
AS
SELECT t.id_titulacion, t.id_persona, t.fecha_juramentacion,
       o.codigo_unidad, u.nombre AS campus,
       a.id_titulo, a.descripcion_oficial AS titulo, a.id_grado, g.nombre AS grado,
       a.id_carrera, c.nombre AS carrera,
       NULLIF(TRIM(p.sexo_registrado), N'') AS sexo,
       p.codigo_pais, pa.nombre AS pais
FROM dbo.titulacion AS t
JOIN dbo.estado_titulacion AS e ON e.id_estado = t.id_estado
JOIN dbo.persona AS p ON p.id_persona = t.id_persona
JOIN dbo.oferta_titulo AS o ON o.codigo_titulo = t.codigo_titulo
JOIN dbo.unidad_academica AS u ON u.codigo_unidad = o.codigo_unidad
JOIN dbo.titulo AS a ON a.id_titulo = o.id_titulo
JOIN dbo.grado_academico AS g ON g.id_grado = a.id_grado
JOIN dbo.carrera AS c ON c.id_carrera = a.id_carrera
LEFT JOIN dbo.pais AS pa ON pa.codigo_pais = p.codigo_pais
WHERE e.nombre = N'VIGENTE';
GO
