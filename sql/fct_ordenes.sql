-- Hecho ordenes. Granularidad: una fila = una orden de mantenimiento.
-- Llave: id_orden.
-- H1 Una fila por llave: si id_orden se repite, se queda la actualizada más recientemente (socrata_actualizado).
CREATE OR REPLACE TABLE mart.fct_ordenes AS
WITH una_por_llave AS (
  SELECT
    *, ROW_NUMBER() OVER (
      PARTITION BY id_orden
      ORDER BY socrata_actualizado DESC, socrata_id) AS n_copia,
    COUNT(*) OVER (PARTITION BY id_orden) AS filas_llave
  FROM staging.stg_ordenes
)
SELECT
  id_orden, id_equipo, tipo_mantenimiento,
  fecha_solicitud, fecha_atencion,
  filas_llave AS filas_en_staging,
  socrata_id AS id_fila
FROM una_por_llave
WHERE n_copia = 1;
