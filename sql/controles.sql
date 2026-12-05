-- Controles de calidad de mart.fct_ordenes: una pregunta por dimensión.
-- El esperado se escribe antes de correr y sale de otra parte (README, bruto, ficha de la API).
-- Regla: si valor <= esperado, OK. Si no, REVISAR: no sigues hasta explicarlo.
WITH c AS (
  SELECT '1 Completitud: órdenes del hecho sin fecha_solicitud' AS control,
    COUNTIF(fecha_solicitud IS NULL) AS valor, 0 AS esperado
  FROM mart.fct_ordenes
  UNION ALL
  SELECT '2 Unicidad: id_orden repetidos en el hecho',
    COUNT(*) - COUNT(DISTINCT id_orden), 0
  FROM mart.fct_ordenes
  UNION ALL
  SELECT '3 Consistencia: filas del bruto menos filas del hecho',
    (SELECT COUNT(*) FROM bruto.ordenes) - (SELECT COUNT(*) FROM mart.fct_ordenes), 39
  UNION ALL
  SELECT '4 Oportunidad: días desde la última solicitud',
    DATE_DIFF(CURRENT_DATE('America/Bogota'), DATE(MAX(fecha_solicitud)), DAY), 2
  FROM mart.fct_ordenes
)
SELECT control, valor, esperado, IF(valor <= esperado, 'OK', 'REVISAR') AS estado
FROM c
ORDER BY control;