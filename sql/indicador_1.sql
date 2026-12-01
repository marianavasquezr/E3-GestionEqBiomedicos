-- Indicador 1: horas entre la solicitud y la atención de una falla, por mes de solicitud (promedio y mediana).
-- Una fila = una orden de mantenimiento · Llave: id_orden.
-- H1 Una fila por llave: si id_orden se repite, se queda la actualizada más recientemente (socrata_actualizado).
-- Entran: Correctivo, con fecha_atencion y sin tiempos negativos (atención antes de la solicitud).
-- La mediana acompaña al promedio porque unas pocas órdenes muy lentas inflan el promedio (julio).
WITH una_por_llave AS (
  SELECT
    *, ROW_NUMBER() OVER (
      PARTITION BY id_orden
      ORDER BY socrata_actualizado DESC, socrata_id) AS n_copia
  FROM staging.stg_ordenes
)
SELECT
  FORMAT_DATETIME('%Y-%m', fecha_solicitud) AS mes,
  COUNT(*) AS filas_que_entran,
  ROUND(AVG(DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE)) / 60, 1) AS horas_promedio_respuesta,
  ROUND(APPROX_QUANTILES(DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE), 2)[OFFSET(1)] / 60, 1) AS horas_mediana_respuesta
FROM una_por_llave
WHERE n_copia = 1
  AND tipo_mantenimiento = 'Correctivo'
  AND fecha_atencion IS NOT NULL
  AND fecha_atencion >= fecha_solicitud
GROUP BY mes
ORDER BY mes;
