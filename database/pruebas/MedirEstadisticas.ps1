param(
    [string]$Servidor = '(localdb)\MSSQLLocalDB',
    [string]$Base = 'SysGraduados',
    [string]$Campus = '1602',
    [int]$Anio = 2022,
    [switch]$SinIndice
)
$ErrorActionPreference = 'Stop'
if ($Campus -notmatch '^[a-zA-Z0-9_-]{1,64}$' -or $Anio -lt 1 -or $Anio -gt 9998) {
    throw 'Campus o año inválido.'
}
$desde = '{0:D4}0101' -f $Anio
$hasta = '{0:D4}0101' -f ($Anio + 1)
$periodo = "fecha_juramentacion >= '$desde' AND fecha_juramentacion < '$hasta'"
$v = 'SELECT COUNT_BIG(*) AS titulaciones, COUNT_BIG(DISTINCT id_persona) AS personas FROM dbo.estadistica_titulacion_vigente'
$consultas = [ordered]@{
    Total = $v
    Anio = "$v WHERE $periodo"
    Campus = "$v WHERE $periodo AND codigo_unidad=N'$Campus'"
}
foreach ($entrada in $consultas.GetEnumerator()) {
    $query = $entrada.Value
    $preparacion = if ($SinIndice) {
        "SET XACT_ABORT ON; BEGIN TRANSACTION; DROP INDEX IF EXISTS IX_titulacion_estado_fecha ON dbo.titulacion;"
    } else { "" }
    $final = if ($SinIndice) { "ROLLBACK;" } else { "" }
    $sql = @"
SET NOCOUNT ON;
$preparacion
$query;
DECLARE @i int=0, @inicio datetime2;
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
WHILE @i < 30 BEGIN
    SET @inicio=SYSUTCDATETIME();
    $query;
    SELECT CONCAT('MUESTRA:',DATEDIFF_BIG(MICROSECOND,@inicio,SYSUTCDATETIME()));
    SET @i+=1;
END;
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
$final
"@
    $salida = @(sqlcmd -S $Servidor -d $Base -E -b -W -h -1 -Q $sql)
    if ($LASTEXITCODE) {throw "Falló $($entrada.Key)"}
    $ms = @($salida | ForEach-Object {if ($_ -match '^MUESTRA:(\d+)') {[long]$Matches[1]/1000}} | Sort-Object)
    $paginas = @($salida | ForEach-Object {if ($_ -match "Table 'titulacion'.*?logical reads (\d+)") {[long]$Matches[1]}})
    $totales = @($salida | Where-Object {$_ -match '^\d+\s+\d+$'} | Sort-Object -Unique)
    if ($ms.Count -ne 30 -or $totales.Count -ne 1 -or $paginas.Count -ne 30) {throw 'Medición incompleta o resultados divergentes.'}
    [pscustomobject]@{
        Consulta = $entrada.Key
        Totales = $totales[0]
        MedianaMs = [math]::Round(($ms[14]+$ms[15])/2,3)
        P95Ms = $ms[28]
        LecturasTitulacion = ($paginas | Measure-Object -Average).Average
    }
}



# Aísla el costo de mantener el índice durante las inserciones de titulaciones.
# La tabla temporal reproduce los índices de escritura y se descarta al cerrar la conexión.
$crearIndice = if (!$SinIndice) {
    'CREATE INDEX IX_prueba_estado_fecha ON #escritura(id_estado,fecha_juramentacion) INCLUDE(codigo_titulo,id_persona);'
} else { '' }
$sqlEscritura = @"
SET NOCOUNT ON;
SELECT TOP (1000) id_persona, codigo_titulo, id_estado, fecha_juramentacion, origen_registro
INTO #muestra FROM dbo.titulacion ORDER BY id_titulacion;
SELECT TOP (0) id_titulacion, id_persona, codigo_titulo, id_estado, fecha_juramentacion, origen_registro
INTO #escritura FROM dbo.titulacion;
CREATE UNIQUE CLUSTERED INDEX PK_prueba ON #escritura(id_titulacion);
CREATE INDEX IX_prueba_evento ON #escritura(id_persona,codigo_titulo,fecha_juramentacion);
$crearIndice
DECLARE @i int=0, @inicio datetime2, @us bigint;
WHILE @i <= 30 BEGIN
    BEGIN TRANSACTION;
    SET @inicio=SYSUTCDATETIME();
    INSERT #escritura (id_persona,codigo_titulo,id_estado,fecha_juramentacion,origen_registro)
        SELECT id_persona,codigo_titulo,id_estado,fecha_juramentacion,origen_registro FROM #muestra;
    SET @us=DATEDIFF_BIG(MICROSECOND,@inicio,SYSUTCDATETIME());
    ROLLBACK;
    IF @i>0 SELECT CONCAT('MUESTRA:',@us);
    SET @i+=1;
END;
"@
$salida = @(sqlcmd -S $Servidor -d $Base -E -b -W -h -1 -Q $sqlEscritura)
if ($LASTEXITCODE) {throw 'Falló la medición de escritura.'}
$ms = @($salida | ForEach-Object {if ($_ -match '^MUESTRA:(\d+)') {[long]$Matches[1]/1000}} | Sort-Object)
if ($ms.Count -ne 30) {throw 'Medición de escritura incompleta.'}
[pscustomobject]@{
    Consulta = 'InsertarHasta1000'
    Totales = 'Tabla temporal'
    MedianaMs = [math]::Round(($ms[14]+$ms[15])/2,3)
    P95Ms = $ms[28]
    LecturasTitulacion = $null
}
