# indicadores-graduacion Specification

## Purpose

Consultar estadísticas agregadas del sistema de graduados con filtros reproducibles y conteos verificables.

## Requirements

### Requirement: Grano y estado
El sistema SHALL cumplir el criterio observable siguiente.

#### Scenario: Grano y estado
- **WHEN** una persona posee dos títulos vigentes y uno anulado
- **THEN** el total devuelve dos titulaciones y una persona.

### Requirement: Agrupaciones
El sistema SHALL cumplir el criterio observable siguiente.

#### Scenario: Agrupaciones
- **WHEN** una persona aparece en dos años y carece de país
- **THEN** cuenta una vez por año y una sola vez en el total; su país figura como Sin registrar.

### Requirement: Rangos
El sistema SHALL cumplir el criterio observable siguiente.

#### Scenario: Rangos
- **WHEN** se consulta 2022 y hay eventos el 31 de diciembre y el 1 de enero siguiente
- **THEN** se incluye únicamente el evento de diciembre.

### Requirement: Equivalencia
El sistema SHALL cumplir el criterio observable siguiente.

#### Scenario: Equivalencia
- **WHEN** se instala el índice en una copia con las mismas filas
- **THEN** todos los resultados antes y después coinciden y el informe registra lecturas lógicas y latencia.
