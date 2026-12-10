-- Hallazgo 2: proporción de órdenes correctivas atendidas después de 48 horas, julio frente al resto.
-- Población y filtros: los mismos de sql/hallazgo_1.sql.
-- Grupos: julio de 2026 frente a mayo, junio, agosto, septiembre y octubre juntos (meses completos).
-- Método B (una proporción): intervalo de 95 % = p ± 1,96 × √(p (1 − p) / n).
-- Si los intervalos no se tocan, la diferencia es más que el azar. No dice por qué.
WITH tiempos AS (
  SELECT
    IF(FORMAT_DATETIME('%Y-%m', fecha_solicitud) = '2026-07', 'Julio', 'Mayo a octubre sin julio') AS grupo,
    DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE) / 60 AS horas
  FROM mart.fct_ordenes
  WHERE tipo_mantenimiento = 'Correctivo'
    AND fecha_atencion IS NOT NULL
    AND fecha_atencion >= fecha_solicitud
    AND DATE(fecha_solicitud) BETWEEN '2026-05-01' AND '2026-10-31'
),
g AS (
  SELECT grupo, COUNTIF(horas > 48) AS casos, COUNT(*) AS total
  FROM tiempos
  GROUP BY grupo
),
p AS (
  SELECT *, SAFE_DIVIDE(casos, total) AS prop FROM g
)
SELECT
  grupo, casos, total,
  ROUND(100 * prop, 1) AS pct,
  ROUND(100 * (prop - 1.96 * SQRT(prop * (1 - prop) / total)), 1) AS ic_bajo,
  ROUND(100 * (prop + 1.96 * SQRT(prop * (1 - prop) / total)), 1) AS ic_alto
FROM p
ORDER BY grupo;
