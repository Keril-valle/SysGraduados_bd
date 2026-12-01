## Context

SQL Server ya dispone de IX_titulacion_evento con id_persona como primera clave para el ETL. En una ejecución de referencia en LocalDB el total vigente fue 5.986 títulos y 4.420 personas, 43 lecturas lógicas de titulacion y 4 ms. Por campus en 2022 fueron 271 títulos en Liberia y 224 en Nicoya, 43 lecturas de titulacion, 1.036 de Worktable y 3 ms. La carga excluyó 151 filas rechazadas.

## Decisions

Crear en database/006_estadisticas_graduacion.sql una vista con una fila por titulación vigente. Relacionar persona, oferta, unidad, título, grado y carrera por sus claves; conservar sexo y país ausentes con LEFT JOIN cuando corresponda. Calcular cada agregado en SQL sobre el conjunto filtrado. Agrupar por claves de catálogo y etiquetar al final. Usar COUNT_BIG y COUNT_BIG(DISTINCT id_persona). Aplicar límites de fecha semiabiertos.

Probar índice no agrupado en titulacion(id_estado, fecha_juramentacion) INCLUDE (codigo_titulo, id_persona). Evaluar oferta_titulo(codigo_unidad, codigo_titulo) si el plan y las lecturas justifican su costo. Mantener los índices de integridad y documentar el costo en importaciones.

## Risks / Trade-offs

Medir total histórico, año con campus y año sin campus en una copia con distribución representativa. Hacer calentamiento y 30 ejecuciones por consulta antes y después, mismos parámetros y filas; registrar mediana, p95, CPU, lecturas por tabla y plan real. Conservar el índice si reduce lecturas en la consulta objetivo y no introduce regresión material en las demás. La medición inicial individual no predice tiempos de producción.

## Resultado de la medición

LocalDB con 5.986 titulaciones vigentes. Cada consulta se calentó y se midió 30 veces por variante con pruebas/MedirEstadisticas.ps1. Los resultados de las consultas coincidieron. El plan de Nicoya en 2022 usó Index Seek sobre IX_titulacion_estado_fecha.

| Consulta | Lecturas de titulacion sin/con índice | Mediana SQL sin/con índice (ms) | p95 SQL sin/con índice (ms) |
|---|---:|---:|---:|
| Total histórico | 43 / 31 | 3,263 / 5,396 | 8,732 / 8,514 |
| Año 2022 | 43 / 5 | 1,005 / <1 | 2,004 / 1,015 |
| Nicoya en 2022 | 43 / 5 | 2,010 / 1,008 | 6,448 / 3,003 |

Se conservó el índice por el beneficio en los cortes que usará el tablero. El total sin filtros tuvo una mediana mayor con el índice. Insertar 1.000 titulaciones en una tabla temporal que reproduce los índices de escritura pasó de 4,448 a 8,619 ms de mediana. Este ensayo aísla el costo de mantener los índices y no representa la duración de una importación completa. La medición por año está cerca de la resolución del reloj local.

Con 006 y 007 instalados, ejecutar pruebas/MedirEstadisticas.ps1 en PowerShell. La opción SinIndice retira únicamente el índice estadístico dentro de una transacción que se revierte. Ejecutarla en una base de desarrollo.
