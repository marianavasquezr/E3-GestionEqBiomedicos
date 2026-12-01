-- Controles del indicador 1
WITH una_por_llave AS (
  SELECT
    *, ROW_NUMBER() OVER (
      PARTITION BY id_orden
      ORDER BY socrata_actualizado DESC, socrata_id) AS n_copia
  FROM staging.stg_ordenes
)
SELECT '01 filas en el staging' AS control, COUNT(*) AS valor FROM una_por_llave
UNION ALL SELECT '02 llaves distintas', COUNT(DISTINCT id_orden) FROM una_por_llave
UNION ALL SELECT '03 filas con n_copia = 1', COUNTIF(n_copia = 1) FROM una_por_llave
UNION ALL SELECT '04 filas que entran al indicador', COUNTIF(n_copia = 1 AND tipo_mantenimiento = 'Correctivo' AND fecha_atencion IS NOT NULL AND fecha_atencion >= fecha_solicitud) FROM una_por_llave
UNION ALL SELECT '05 correctivas con atención antes de la solicitud (excluidas)', COUNTIF(n_copia = 1 AND tipo_mantenimiento = 'Correctivo' AND fecha_atencion < fecha_solicitud) FROM una_por_llave
ORDER BY control;
