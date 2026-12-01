-- Indicador 1 desde el hecho mart.fct_ordenes (una fila por id_orden, sin CTE).
-- Mismos filtros que sql/indicador_1.sql: Correctivo, con fecha_atencion y sin tiempos negativos.
SELECT
  FORMAT_DATETIME('%Y-%m', fecha_solicitud) AS mes,
  COUNT(*) AS filas_que_entran,
  ROUND(AVG(DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE)) / 60, 1) AS horas_promedio_respuesta,
  ROUND(APPROX_QUANTILES(DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE), 2)[OFFSET(1)] / 60, 1) AS horas_mediana_respuesta
FROM mart.fct_ordenes
WHERE tipo_mantenimiento = 'Correctivo'
  AND fecha_atencion IS NOT NULL
  AND fecha_atencion >= fecha_solicitud
GROUP BY mes
ORDER BY mes;
