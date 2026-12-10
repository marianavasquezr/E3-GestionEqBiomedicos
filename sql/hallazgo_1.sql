-- Hallazgo 1: horas entre la solicitud y la atención de las órdenes correctivas, por mes de solicitud.
-- Población: órdenes correctivas del Hospital Monteverde (datos sintéticos), con fecha_atencion
--   y sin tiempos negativos (los mismos filtros de sql/indicador_1.sql).
-- Periodo: mayo a octubre de 2026, meses completos. Noviembre queda fuera (llega del 2 al 18).
-- Unidad: horas. Método C (un tiempo con valores extremos): promedio, mediana y percentil 90.
WITH tiempos AS (
  SELECT
    FORMAT_DATETIME('%Y-%m', fecha_solicitud) AS mes,
    DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE) / 60 AS horas
  FROM mart.fct_ordenes
  WHERE tipo_mantenimiento = 'Correctivo'
    AND fecha_atencion IS NOT NULL
    AND fecha_atencion >= fecha_solicitud
    AND DATE(fecha_solicitud) BETWEEN '2026-05-01' AND '2026-10-31'
)
SELECT DISTINCT
  mes,
  COUNT(*) OVER (PARTITION BY mes) AS n,
  ROUND(AVG(horas) OVER (PARTITION BY mes), 1) AS promedio,
  ROUND(PERCENTILE_CONT(horas, 0.5) OVER (PARTITION BY mes), 1) AS mediana,
  ROUND(PERCENTILE_CONT(horas, 0.9) OVER (PARTITION BY mes), 1) AS p90,
  COUNTIF(horas > 48) OVER (PARTITION BY mes) AS mas_de_48h
FROM tiempos
ORDER BY mes;
