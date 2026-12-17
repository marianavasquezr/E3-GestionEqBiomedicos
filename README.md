# Tiempo de respuesta ante fallas de equipos biomédicos: cuánto tarda en atenderse una orden correctiva y cuándo se sale de lo normal

Equipo E3 · Análisis de Datos Intermedio · Estud-IA (Capa 2) · Hospital Monteverde (ficticio, datos sintéticos)

**En cinco líneas**

- **Para quién:** quien coordina el mantenimiento de equipos biomédicos y decide cada mes qué equipos críticos atender primero.
- **Pregunta:** ¿cuánto tarda el hospital en atender una falla (una orden de mantenimiento correctivo), mes a mes, y cuándo se sale de lo normal?
- **Datos:** API simulada del Hospital Monteverde, conjunto `ordenes`: 1390 filas esperadas = 1390 traídas (corrida del 19 de noviembre de 2026), 1351 órdenes únicas.
- **Hallazgo:** de mayo a octubre de 2026, la mediana del tiempo de respuesta estuvo entre 4,0 y 4,8 horas en cinco de los seis meses; en julio, el 15,7 % de las órdenes correctivas se atendió después de 48 horas, frente al 2,7 % en los demás meses.
- **Límite:** son datos sintéticos de un hospital que no existe; no dicen por qué julio fue distinto ni qué equipos fueron.

## 1. El problema

| Campo | Respuesta |
|---|---|
| Usuario y decisión | Quien coordina el mantenimiento de equipos biomédicos decide cada mes qué equipos críticos atender primero |
| Pregunta (como quedó) | ¿Cuánto tarda el hospital en atender una falla, mes a mes, y cuándo se sale de lo normal? Población: órdenes de mantenimiento correctivo con fecha de atención. Periodo: mayo a octubre de 2026 (meses completos) |
| Pregunta del brief | ¿Qué equipos críticos (glucómetros, bombas de infusión, máquinas de gases) fallan más y cuáles se deben priorizar? Queda en «7. Qué sigue»: para responderla falta cruzar las órdenes con el inventario de equipos |
| Indicador | Horas entre `fecha_solicitud` y `fecha_atencion` de las órdenes correctivas, por mes de solicitud: promedio, mediana y percentil 90 |
| No vamos a construir | Predicción de fallas, una app web ni cambios en la API. Las conclusiones no valen para un hospital real |

## 2. La fuente

| Campo | Respuesta |
|---|---|
| Fuente | API simulada del Hospital Monteverde (hospital ficticio, datos sintéticos), construida por el profesor a partir de nuestro brief: https://github.com/santiagom26cc/api-hospital-monteverde |
| Conjuntos | Órdenes: `http://localhost:8080/resource/ordenes.json` · Inventario de equipos: `http://localhost:8080/resource/equipos.json`. La API corre en Cloud Shell (ver sección 3): no es una dirección pública y no pide clave |
| Una fila es | Una orden de mantenimiento (preventivo o correctivo) de un equipo |
| Llave | `id_orden`. En el bruto se repite en 39 filas; en el staging y en el hecho hay una fila por llave |
| Actualización | La API publica cada día a las 00:00 (hora de Colombia) lo registrado el día anterior. Nuestra corrida: 19 de noviembre de 2026, 08:28, con datos hasta el 18 de noviembre |
| Cifra de control | `ordenes`: esperadas 1390 = traídas 1390 · `equipos`: esperadas 682 = traídas 682 (`conteos.csv`, estado «completa») |

En `conteos.csv` también queda la corrida de las 08:42 del 19 de noviembre, que trajo 1000 de 1390 y quedó «incompleta»: fue la falla provocada a propósito para ver que la cifra de control avisa. Esa corrida no se cargó.

## 3. Cómo repetirlo

- **Entrada:** el archivo `.env`, que no se sube. Solo necesita `API_URL`.
- **Entorno:** Cloud Shell y BigQuery (zona de pruebas). Nada que instalar: los scripts usan la biblioteca estándar de Python (`perfil.py`, opcional, usa pandas, que ya viene en Cloud Shell).
- **Orden:** de la API a los hallazgos, como sigue.

```bash
# 1 Arranca la API con la fecha de nuestra corrida, para obtener los mismos datos
git clone https://github.com/santiagom26cc/api-hospital-monteverde.git ~/api-hospital
API_FECHA_CORTE=2026-11-19 python3 ~/api-hospital/api_hospital.py &

# 2 Entrada: en la carpeta del repositorio
cp .env.example .env
# En .env: API_URL=http://localhost:8080/resource/ordenes.json

# 3 Extrae y carga las órdenes
python3 extraer.py
python3 preparar_carga.py
bq mk --dataset --location=US bruto     # solo la primera vez
bq load ...                             # el comando que imprime preparar_carga.py

# 4 Extrae y carga el inventario de equipos
# En .env: API_URL=http://localhost:8080/resource/equipos.json
python3 extraer.py
python3 preparar_carga.py
bq load ...                             # el comando que imprime preparar_carga.py

# 5 Staging, hecho, controles, indicador y hallazgos
bq mk --dataset --location=US staging   # solo la primera vez
bq mk --dataset --location=US mart      # solo la primera vez
bq query --use_legacy_sql=false < sql/stg_ordenes.sql
bq query --use_legacy_sql=false < sql/controles_stg.sql
bq query --use_legacy_sql=false < sql/fct_ordenes.sql
bq query --use_legacy_sql=false < sql/controles.sql
bq query --use_legacy_sql=false < sql/controles_indicador.sql
bq query --use_legacy_sql=false < sql/indicador_1_desde_hecho.sql
bq query --use_legacy_sql=false < sql/hallazgo_1.sql
bq query --use_legacy_sql=false < sql/hallazgo_2.sql

# 6 Salida: 1390 = 1390 · staging 1351 · hecho 1351 · 3 controles OK y oportunidad REVISAR · 521 en el indicador · julio 15,7 % frente a 2,7 %
```

**Qué debería salir**

| Paso | Debería salir |
|---|---|
| `extraer.py` (órdenes · equipos) | 1390 = 1390 · 682 = 682, estado «completa» en `conteos.csv` |
| `bruto.ordenes` · `bruto.equipos` | 1390 filas · 682 filas (el `COUNT(*)` que imprime `preparar_carga.py`) |
| `sql/controles_stg.sql` | Staging: 1351 filas y 1351 `id_orden` distintos; `tipo_mantenimiento` pasa de 9 valores a 2; 0 fechas de solicitud sin convertir |
| `mart.fct_ordenes` | 1351 filas, 1351 llaves |
| `sql/controles.sql` | Completitud 0 OK · Unicidad 0 OK · Consistencia 39 OK · Oportunidad REVISAR (límite declarado en la sección 5) |
| `sql/controles_indicador.sql` | 521 órdenes entran al indicador · 2 excluidas por tiempo negativo |
| `sql/hallazgo_1.sql` | 6 meses con 82, 83, 70, 76, 88 y 82 órdenes (481); julio: mediana 7,4 h, percentil 90 453,1 h, 11 órdenes de más de 48 h |
| `sql/hallazgo_2.sql` | Julio 11 de 70 = 15,7 % (7,2 a 24,2) · resto 11 de 411 = 2,7 % (1,1 a 4,2) |

Sin `API_FECHA_CORTE=2026-11-19`, la API publica hasta el día anterior a hoy: las cifras de control salen más grandes y los hallazgos pueden cambiar.

## 4. La cadena

**El camino:** API (`ordenes.json`) → `data/raw` (JSON) → `data/bq` (una fila por línea) → `bruto.ordenes` → `staging.stg_ordenes` → `mart.fct_ordenes` → indicador y hallazgos.

| Capa | Tabla · archivo | Filas · regla |
|---|---|---|
| Bruto (como llegó de la API, todo texto) | `bruto.ordenes` · `preparar_carga.py` | 1390 |
| Bruto | `bruto.equipos` · `preparar_carga.py` | 682 · cargado, todavía sin staging |
| Staging (vista) | `staging.stg_ordenes` · `sql/stg_ordenes.sql` | 1351 · **T1** `tipo_mantenimiento` de 9 formas a 2 (`Preventivo`, `Correctivo`) · **T2** `fecha_solicitud` y `fecha_atencion` de dos formatos de texto a fecha-hora · **T3** una fila por `id_orden`, la de `fecha_registro` más reciente: quita 39 repetidas (20 copias exactas, 10 que solo cambian `fecha_registro`, 9 que cambian `fecha_cierre`) |
| Hecho (tabla) | `mart.fct_ordenes` · `sql/fct_ordenes.sql` | 1351 · **H1** una fila por llave: no quita ninguna, porque el staging ya trae una |
| Dimensión | No la construimos | — |
| Indicador | `sql/indicador_1_desde_hecho.sql` | 535 correctivas → 523 con `fecha_atencion` → 521 sin tiempos negativos |

**Diccionario del hecho** (`mart.fct_ordenes`, una fila = una orden de mantenimiento)

| Columna | Tipo | Qué es |
|---|---|---|
| `id_orden` | STRING | La llave: una fila por orden |
| `id_equipo` | STRING | El equipo de la orden. Para saber qué tipo de equipo es, falta cruzarlo con `bruto.equipos` |
| `tipo_mantenimiento` | STRING | `Preventivo` o `Correctivo` (T1). El indicador usa solo `Correctivo` |
| `fecha_solicitud` | DATETIME | Cuándo se pidió la atención (T2). Define el mes de la orden |
| `fecha_atencion` | DATETIME | Cuándo se atendió (T2). Vacía en 66 órdenes, que quedan fuera del indicador |
| `filas_en_staging` | INT64 | Cuántas filas tenía la llave en el staging: 1 en todas |
| `id_fila` | STRING | Linaje: el `socrata_id` de la fila del bruto de donde salió |

El tiempo de respuesta se calcula en horas: `DATETIME_DIFF(fecha_atencion, fecha_solicitud, MINUTE) / 60`.

## 5. Calidad

Controles sobre `mart.fct_ordenes` (`sql/controles.sql`). Cada esperado se escribió antes de correr.

| Control | Esperado · de dónde sale | Salió |
|---|---|---|
| Completitud: órdenes sin `fecha_solicitud` | 0 · ninguna venía vacía en el bruto, y sin ella no hay tiempo de respuesta | 0 · OK |
| Unicidad: `id_orden` repetidos en el hecho | 0 · una fila por orden (T3 y H1) | 0 · OK |
| Consistencia: filas del bruto menos filas del hecho | 39 · las repetidas que quita T3 (20 + 10 + 9) | 39 · OK |
| Oportunidad: días desde la última solicitud | ≤ 2 · la API publica cada día lo del día anterior | 15 · REVISAR (límite declarado) |

**Lo vi fallar:** cambiamos `id_orden` por `tipo_mantenimiento` en el control de unicidad y dio 1349 (REVISAR). Lo dejamos como estaba y volvió a dar 0 (OK).

**Límites de calidad que conocemos:**
- Oportunidad da REVISAR porque el bruto es la foto del 19 de noviembre (la última solicitud es del 18). No se cambió el esperado para que diera OK: se resuelve con una nueva extracción. El número de días sigue creciendo cada vez que se corre.
- 2 órdenes correctivas tienen la atención antes de la solicitud (mayo y agosto). No se corrigieron: se excluyen del indicador y se cuentan. Ninguno de los cuatro controles las detecta.
- 66 órdenes no tienen `fecha_atencion` (12 de ellas correctivas): quedan fuera del tiempo de respuesta.
- Columnas que siguen sin limpiar en el staging: `servicio_reporta` (10 formas para unos 6 servicios), `equipo_fuera_servicio` (6 formas de Sí y No), `prioridad` (palabras mezcladas con números), `costo_repuestos` y `costo_servicio_externo` (texto), `fecha_programada` y `fecha_cierre` (texto). El indicador no las usa.

## 6. Conclusión

**Hallazgo 1 (`sql/hallazgo_1.sql`):** en las órdenes correctivas del Hospital Monteverde, de mayo a octubre de 2026, la mediana del tiempo de respuesta estuvo entre 4,0 y 4,8 horas en cinco de los seis meses. En julio la mediana fue 7,4 h, pero el promedio subió a 93,7 h y el percentil 90 a 453,1 h, frente a un percentil 90 de entre 22,2 y 30,5 h en los demás meses.

| Mes | Órdenes | Promedio (h) | Mediana (h) | Percentil 90 (h) | Más de 48 h |
|---|---|---|---|---|---|
| 2026-05 | 82 | 10.4 | 4.2 | 24.1 | 1 |
| 2026-06 | 83 | 10.5 | 4.0 | 22.2 | 3 |
| 2026-07 | 70 | 93.7 | 7.4 | 453.1 | 11 |
| 2026-08 | 76 | 13.4 | 4.8 | 30.5 | 3 |
| 2026-09 | 88 | 8.8 | 4.0 | 24.0 | 1 |
| 2026-10 | 82 | 10.1 | 4.1 | 23.6 | 3 |

**Hallazgo 2 (`sql/hallazgo_2.sql`):** en julio de 2026, 11 de 70 órdenes correctivas (15,7 %; intervalo de 95 %: 7,2 a 24,2) se atendieron después de 48 horas, frente a 11 de 411 en mayo, junio, agosto, septiembre y octubre juntos (2,7 %; intervalo de 95 %: 1,1 a 4,2).

**¿Cuánto confiar?** El indicador es un tiempo con valores extremos: por eso la mediana y el percentil 90 acompañan al promedio (método C). Para saber si julio fue distinto de verdad usamos la proporción de órdenes de más de 48 horas con su intervalo de 95 % (método B): los intervalos no se tocan, así que la diferencia es más que el azar. Cada grupo tiene 11 casos, apenas por encima del mínimo de 10 que pide la fórmula. Solo se usan meses completos: noviembre llega del 2 al 18 y queda fuera.

**Lo que no dice:** por qué julio tuvo más órdenes lentas; qué equipos críticos fallan más o se atienden más lento; si la mediana de julio es distinta de la de los otros meses más allá del azar (no se probó); si julio se repite cada año (solo hay seis meses completos). Y son datos sintéticos: no valen para un hospital real.

**Conclusión:** en las órdenes correctivas del Hospital Monteverde (datos sintéticos), entre mayo y octubre de 2026, el tiempo típico de respuesta estuvo entre 4,0 y 4,8 horas en cinco de los seis meses. En julio, la proporción de órdenes atendidas después de 48 horas fue 15,7 %, frente a 2,7 % en los otros meses: una diferencia mayor que la que da el azar, concentrada en las órdenes más lentas. No dice por qué pasó, qué equipos fueron ni si se repite cada año.

**Recomendación:** para quien coordina el mantenimiento, seguir cada mes la proporción de órdenes correctivas atendidas después de 48 horas, junto con la mediana, y no solo el promedio, porque en julio 11 de 70 órdenes llevaron el promedio a 93,7 horas mientras la mitad se atendió en menos de 7,4 horas. Antes de decidir qué equipos priorizar, revisar qué tienen en común esas 11 órdenes (servicio, equipo, ejecutor y causa) y cruzarlas con el inventario de equipos.

## 7. Qué sigue

**Mejora siguiente:** preparar el inventario de equipos (`bruto.equipos`) con su staging y una dimensión `mart.dim_equipos`, y cruzarla con el hecho contando el JOIN (filas y órdenes antes = después). Con eso se responde la pregunta del brief: qué equipos críticos fallan más y cuáles priorizar, empezando por las 11 órdenes lentas de julio. Antes hay que resolver los `id_equipo` de las órdenes que no aparecen en el inventario porque vienen en otro formato (`perfil.py`, sección 4).

**Lo que no alcanzamos:**
- Los indicadores 2 y 3 del brief: cumplimiento del preventivo y disponibilidad de equipos.
- El reporte mensual con los tres indicadores y la lista priorizada, que era el «Terminó bien si…» del brief.
- Las reglas pendientes del staging (sección 5) y un control que cuente las órdenes con la atención antes de la solicitud (esperado 2).
- Una nueva extracción para que el control de oportunidad vuelva a OK.
- La extracción no corre sola: se corre a mano en Cloud Shell.

**Lo simulado:** la fuente es una API construida para el curso, con datos sintéticos de un hospital que no existe. Corre en Cloud Shell (`localhost`), no en internet.

**Datos y permisos:** fuente sintética, sin datos personales reales (Ley 1581): el hospital, los técnicos, los proveedores y los pacientes de la API son inventados. Ni `.env` ni `data/` se suben al repositorio (`.gitignore`).

---

## Anexo: el camino del curso

Lo que escribimos en cada sesión (S2 a S8), sin borrar: el brief, el contrato de datos, la bitácora de decisiones y las respuestas de cada cierre. Las secciones 1 a 7 lo resumen; aquí están el detalle y la historia de las decisiones.

### Brief v2

| Campo | Respuesta |
|---|---|
| Usuario y decisión | Quien coordina el mantenimiento de equipos biomédicos decide cada mes qué equipos críticos atender primero |
| Pregunta | ¿Qué equipos críticos (glucómetros, bombas de infusión, máquinas de gases) fallan más y cuáles se deben priorizar? |
| Fuente con API | API del Hospital Monteverde (hospital ficticio, datos sintéticos): https://github.com/santiagom26cc/api-hospital-monteverde |
| Qué representa una fila |Una orden de mantenimiento |
| Campo que la identifica | id_orden |
| Cada cuánto se actualiza | La fuente: cada día a las 00:00 (hora de Colombia), con lo registrado el día anterior; el reporte: cada mes |
| Dato a confirmar | Que id_orden no se repita (sobre todo en las órdenes de Sede Norte, cargadas desde planilla), que las fechas de solicitud, atención y cierre estén completas y que los valores, que llegan como texto, se conviertan bien |
| Tres indicadores | 1. Tiempo de respuesta ante fallas · 2. Cumplimiento del preventivo · 3. Disponibilidad de equipos |
| Terminó bien si… | Las filas cargadas son iguales al count(*) de la API (1390 = 1390), no hay id_orden repetidos en el staging ni en el hecho (1351 = 1351), el indicador desde el hecho da lo mismo que desde la consulta mes por mes (521 filas) y el reporte mensual muestra los tres indicadores y una lista priorizada |
| No vamos a construir | Predicción de fallas, una app web, ni cambios en la API. Las conclusiones no valen para un hospital real |

### Contrato de datos

- Una fila es: una orden de mantenimiento de un equipo.
- La identifica: `id_orden`.
- Si llega una fila repetida: se conserva una sola y se anota cuántas se quitaron.
- Si falta un campo: se marca como sin dato; no se inventa. Si falta la fecha de atención, la orden queda fuera del tiempo de respuesta.
- Los valores llegan como texto y los campos vacíos no aparecen en la fila; se convierten fechas y números antes de calcular.

### Bitácora de decisiones

| Fecha | Decisión | Por qué |
|---|---|---|
| 2026-11-17 | Usar la API del Hospital Monteverde como fuente | No hay acceso a datos reales de un hospital y las fallas no se publican en portales abiertos. Por ende, el profesor construyó una base simulada a partir de nuestro brief |
| 2026-11-24 | Perfilar el bruto con `perfil.py` (pandas) antes de limpiar | La API no agrupa; un script deja las cifras repetibles por cualquiera del equipo. Las reglas del staging salen de este perfil (ver «Perfil de la fuente») |
| 2026-12-01 | Excluir del indicador 1 las correctivas con la atención antes de la solicitud y poner la mediana junto al promedio | 2 órdenes (mayo y agosto) dan tiempos negativos; en julio 11 de 70 pasan de 48 h y el promedio (93.7 h) se aleja de la mediana (7.3 h) · 523 − 2 = 521 filas que entran |
| 2026-12-10 | Comparar solo de mayo a octubre y medir julio con la proporción de órdenes atendidas después de 48 horas, con su intervalo de 95 % | Noviembre llega del 2 al 18 (incompleto). El promedio de julio lo inflan pocas órdenes muy lentas; el intervalo dice si la diferencia con los otros meses es más que el azar |

### Reglas del repositorio

- Es público: nada de datos personales, contraseñas, tokens ni llaves.
- Las credenciales van en un archivo `.env`, que Git ignora (ver `.gitignore`). `.env.example` muestra qué variables hacen falta, sin valores.
- Cada commit explica en su mensaje qué se decidió y por qué.

### Carga y staging

**Carga (bruto):** `bruto.ordenes`, 1390 filas = 1390 traídas (conteos.csv); `bruto.equipos`, 682 = 682. Todo como texto, tal como llegó de la API.

**Qué representa una fila:** una orden de mantenimiento, identificada por `id_orden`. En el bruto no se cumplía (1390 filas y 1351 `id_orden` distintos); en el staging, sí.

**Staging:** vista `staging.stg_ordenes` (`sql/stg_ordenes.sql`). Tres reglas:
- **T1** · `tipo_mantenimiento` llegaba escrito de 9 formas (`CORRECTIVO`, `Corr.`, `Prev.`, espacios al final…). Todas significan Preventivo o Correctivo y se unifican. Ejemplo: `CORRECTIVO` (86 filas) → `Correctivo`.
- **T2** · `fecha_solicitud` y `fecha_atencion` llegaban en dos formatos según el canal (Web: `2026-11-18T13:42:00.000`; Planilla: `29/09/2026 07:00`). Pasan a fecha-hora real. La planilla se lee como día/mes/año. Si no convierte, queda nulo.
- **T3** · `id_orden` llegaba repetido en 39 filas: 20 copias exactas, 10 que solo cambian `fecha_registro` y 9 que cambian `fecha_cierre`. Se conserva una fila por `id_orden`, la de `fecha_registro` más reciente. 

| Control | Antes (bruto) | Después (staging) | ¿Es lo esperado? |
|---|---|---|---|
| Filas | 1390 | 1351 | Sí: T3 quitó las 39 repetidas |
| `id_orden` distintos | 1351 | 1351 | Sí: una fila por llave |
| `tipo_mantenimiento` (valores distintos) | 9 | 2 | Sí: T1 unió las formas de escribir Preventivo y Correctivo |
| `fecha_solicitud` vacías | 0 | 0 | Sí: ninguna venía vacía |
| `fecha_solicitud` con texto que no convirtió | 0 | — | Sí: T2 convirtió todas |
| `fecha_atencion` vacías | 67 | 66 | Sí: 67 venían vacías de origen; la que baja es de una fila repetida que T3 descartó |
| `fecha_atencion` con texto que no convirtió | 0 | — | Sí: T2 convirtió todas |

#### De dónde viene cada columna

Las 24 columnas del staging (`staging.stg_ordenes`) vienen de `bruto.ordenes`, que es el bruto de la API tal como llegó. Tres columnas cambian de valor o de tipo (T1 y T2) y las demás pasan igual. T3 no cambia columnas, solo quita filas repetidas.

| Columna en el staging | Viene de (bruto) | Regla |
|---|---|---|
| socrata_id | `:id` de la API | Pasa igual. Renombrada por `preparar_carga.py` (BigQuery no admite `:` en los nombres) |
| socrata_creado | `:created_at` de la API | Pasa igual (texto). Renombrada por `preparar_carga.py` |
| socrata_actualizado | `:updated_at` de la API | Pasa igual (texto). Renombrada por `preparar_carga.py`. Desempata en T3 |
| id_orden | id_orden | Pasa igual. Es la llave: T3 deja una fila por valor |
| id_equipo | id_equipo | Pasa igual |
| servicio_reporta | servicio_reporta | Pasa igual. Pendiente: 10 valores para unos 6 servicios (Hospitalización escrita de 4 formas = 406 filas; Urgencias de 2 = 291; `Piso 3 - Hospitalización` = 37, por confirmar si es el mismo servicio) |
| tipo_mantenimiento | tipo_mantenimiento | **T1:** 9 formas de escribirlo pasan a `Preventivo` o `Correctivo` |
| fecha_programada | fecha_programada | Pasa igual (texto). Pendiente: convertir a fecha |
| fecha_solicitud | fecha_solicitud | **T2:** texto en dos formatos pasa a fecha-hora (DATETIME) |
| fecha_atencion | fecha_atencion | **T2:** texto en dos formatos pasa a fecha-hora (DATETIME). Quedan 66 vacías, que ya venían vacías de origen |
| fecha_cierre | fecha_cierre | Pasa igual (texto). Pendiente: convertir a fecha. Es la columna que cambia en 9 órdenes repetidas |
| estado | estado | Pasa igual |
| equipo_fuera_servicio | equipo_fuera_servicio | Pasa igual. Pendiente: `Sí`/`SI`/`si` (1330 filas) y `No`/`NO`/`no` (60) son dos valores escritos de 6 formas |
| tipo_ejecutor | tipo_ejecutor | Pasa igual |
| responsable | responsable | Pasa igual |
| costo_repuestos | costo_repuestos | Pasa igual (texto). Pendiente: en la muestra del profe hay valores como `$220.000`; convertir a número |
| costo_servicio_externo | costo_servicio_externo | Pasa igual (texto). Pendiente: igual que costo_repuestos |
| canal_registro | canal_registro | Pasa igual (`Web` o `Planilla`). Explica los dos formatos de fecha |
| fecha_registro | fecha_registro | Pasa igual (texto). T3 la lee como fecha solo para ordenar y escoger la fila más reciente |
| observaciones | observaciones | Pasa igual |
| prioridad | prioridad | Pasa igual. Pendiente: 844 nulas (coincide con los 844 preventivos, por verificar); `Alta`/`Media`/`Baja` (460) mezclados con `1`/`2`/`3` (86), cuyo significado hay que confirmar con el profe |
| falla_reportada | falla_reportada | Pasa igual |
| causa | causa | Pasa igual |
| archivo_origen | archivo_origen | Pasa igual |

### Mi consulta en 3 respuestas (S4)
Consulta: sql/stg_ordenes.sql
1. En tus controles, las `fecha_atencion` vacías dan 67 en el bruto y 66 en el staging. ¿Por qué cambia esa cifra?
   Respuesta: Porque T3 descartó una fila repetida de un id_orden que venía con fecha_atencion vacía. T2 no llena fechas, solo las convierte, así que la diferencia viene de quitar esa fila.
2. ¿Por qué la regla T3 se queda con la fila de `fecha_registro` más reciente de cada `id_orden` y no con otra?
   Respuesta: Porque en los ejemplos que revisamos, la versión vieja tiene la fecha_registro anterior a la atención y al cierre, y la nueva se registra después y con un cierre más tardío, así que parece una corrección
3. Si mañana la API publica órdenes con `fecha_solicitud` en un formato que T2 no conoce (por ejemplo `2026/11/27 08:00`), ¿qué pasaría con esas filas en el staging y cuál de tus controles te lo mostraría?
   Respuesta: Quedarían con fecha_solicitud en nulo, sin error y sin perder la fila, porque SAFE.PARSE_DATETIME devuelve nulo cuando no puede convertir. Lo mostraría el control 08 (fecha_solicitud con texto que no convirtió), que hoy da 0 y dejaría de serlo. Esas órdenes no entrarían en el tiempo de respuesta.
   El control 08 cuenta las fechas de solicitud que traen texto pero que T2 no pudo convertir. Hoy da 0; si algún día sube, significa que llegó un formato nuevo.

### Mi indicador (S6)

**Pregunta:** ¿cuánto tarda el hospital en atender una falla, mes a mes?
**Indicador 1:** horas entre `fecha_solicitud` y `fecha_atencion` de las órdenes Correctivo, por mes de solicitud (promedio y mediana). Consulta: `sql/indicador_1.sql`.

Una fila de `staging.stg_ordenes` = una orden de mantenimiento · Llave: `id_orden`.
Granularidad: 1351 filas = 1351 llaves = 1351 llaves con sus valores.
H1: si `id_orden` se repite, se queda la actualizada más recientemente (`socrata_actualizado`). El staging ya trae una por llave; la regla queda escrita como salvaguarda.

| Control | Esperaba | Salió | ¿Cuadra? |
|---|---|---|---|
| Llaves distintas = filas con n_copia = 1 | iguales (1351) | 1351 = 1351 | Sí |
| Filas que entran al indicador | 521 | 521 | Sí |
| Correctivas con atención antes de la solicitud (excluidas) | 2 | 2 | Sí |

Resultado:

| Mes | Filas que entran | Horas promedio | Horas mediana |
|---|---|---|---|
| 2026-05 | 82 | 10.4 | 4.1 |
| 2026-06 | 83 | 10.5 | 4.0 |
| 2026-07 | 70 | 93.7 | 7.3 |
| 2026-08 | 76 | 13.4 | 4.8 |
| 2026-09 | 88 | 8.8 | 4.0 |
| 2026-10 | 82 | 10.1 | 4.1 |
| 2026-11 | 40 | 10.5 | 3.6 |

**Lo que este indicador no dice:**
- Noviembre es un mes incompleto: la fuente llega hasta el corte del 19 de noviembre.
- Quedan fuera 2 órdenes con la atención antes de la solicitud (mayo y agosto): un tiempo negativo no tiene sentido. No se corrigieron; se excluyen y se cuentan.
- Quedan fuera 12 correctivas sin `fecha_atencion` (535 correctivas, 523 con atención).
- Julio: el promedio (93.7 h) está muy por encima de la mediana (7.3 h). 11 de sus 70 órdenes pasaron de 48 horas (los otros meses tienen entre 0 y 3). No sabemos la causa: es una pregunta abierta, no una conclusión.
- No separa equipos críticos (glucómetros, bombas de infusión, máquinas de gases): falta cargar y preparar la tabla de equipos.


### Mi hecho (S6)

Una fila de `mart.fct_ordenes` = una orden de mantenimiento, identificada por `id_orden` (`sql/fct_ordenes.sql`).
Filas del staging → filas del hecho: 1351 → 1351. El staging ya traía una fila por llave, así que H1 no quita ninguna.
Llaves = filas en el hecho: 1351 = 1351.
El indicador desde el hecho (`sql/indicador_1_desde_hecho.sql`) = el de la consulta (`sql/indicador_1.sql`): Sí, mes por mes (521 filas en total).


### Mi consulta en 3 respuestas (S6)
Consulta: sql/indicador_1.sql
1. En tus controles, el 04 da 521 filas que entran y el 05 da 2. ¿Cómo se relacionan con las 523 correctivas con fecha_atencion y por qué las 2 no entran?
   Respuesta: De las 523 correctivas con fecha_atencion, 2 (una en mayo y una en agosto) tienen la atención antes de la solicitud. Un tiempo de respuesta negativo no tiene sentido, así que no entran al indicador y las cuenta el control 05. Por eso 523 − 2 = 521, que es lo que da el control 04.
2. Tu staging ya tiene una fila por id_orden. ¿Para qué sirve el ROW_NUMBER() con n_copia = 1 y qué pasaría si mañana llegara un id_orden repetido?
   Respuesta: ROW_NUMBER() numera las filas de cada id_orden (1, 2, 3…) según el orden que le doy: la actualizada más recientemente primero. Hoy cada id_orden tiene una sola fila, así que todas valen 1 y el filtro no quita nada. Si mañana llegara un id_orden repetido, una de sus filas tendría n_copia = 1 y la otra n_copia = 2, y el WHERE n_copia = 1 dejaría solo una, así que la orden no se contaría doble.
3. En julio el promedio es 93.7 horas y la mediana 7.3. ¿Qué te dice y qué no te dice cada cifra, y qué habría que averiguar antes de concluir algo?
   Respuesta: El promedio dice cuántas horas tardó en promedio el hospital en atender una falla, pero lo inflan unas pocas órdenes muy lentas: 11 de las 70 de julio pasaron de 48 horas. La mediana (7.3 h) muestra lo típico: la mayoría se atendió en un tiempo normal. Ninguna de las dos explica por qué julio fue más lento. Antes de concluir habría que ver si esas 11 órdenes comparten servicio, equipo o ejecutor y si hubo una acumulación de pendientes.

### Mis controles (S7)

Controles de calidad sobre `mart.fct_ordenes` (una fila = una orden de mantenimiento, llave `id_orden`). Cada control tiene un esperado escrito antes de correr y la fuente de donde sale. El SQL está en `sql/controles.sql`.

| Control | Esperado | De dónde sale | Salió | Estado |
|---|---|---|---|---|
| Completitud: órdenes del hecho sin `fecha_solicitud` | 0 | En el bruto 0 órdenes venían sin `fecha_solicitud` (control 07 de `controles_stg.sql`), y sin ella no se puede calcular el tiempo de respuesta | 0 | OK |
| Unicidad: `id_orden` repetidos en el hecho | 0 | El grano del hecho es una fila por orden, y la regla T3 deja una fila por `id_orden` | 0 | OK |
| Consistencia: filas del bruto menos filas del hecho | 39 | Las 39 filas repetidas que quita T3 (20 copias exactas + 10 que solo cambian `fecha_registro` + 9 que cambian `fecha_cierre`), documentadas en este README | 39 | OK |
| Oportunidad: días desde la última `fecha_solicitud` | ≤ 2 | La API publica cada día a las 00:00 (hora Colombia) lo del día anterior | 15 | REVISAR (límite declarado) |

**Qué no controlo con esto:** `fecha_atencion` puede venir vacía (66 órdenes). No la uso en completitud porque una orden aún abierta puede no tenerla todavía; se cuenta aparte en el indicador.

**Límite declarado:** el bruto es una foto de la extracción del 19 de noviembre. El control de oportunidad da REVISAR (15 días) porque la última solicitud es del 18 de noviembre y la API ya publicó datos más recientes. No se cambió el esperado para que diera OK; se resuelve con una nueva extracción.

Lo vi fallar: cambié id_orden por tipo_mantenimiento en el control de unicidad y el control dio 1349 (REVISAR). Lo dejé como estaba y volvió a dar 0 (OK).

### Mi consulta en 3 respuestas (S7)
Consulta: sql/controles.sql
1. Tu control de consistencia compara las filas del bruto con las del hecho y espera 39, no 0. ¿Qué error del mundo real detecta ese control, y qué te diría si un día diera 45 o 30 en vez de 39?
   Respuesta: Detecta que se pierdan o se multipliquen filas entre dos capas sin una regla escrita que lo explique. El 39 sale de mi README: son las filas repetidas que quita T3 (20 + 10 + 9). Si diera 45, se perderían 6 filas más de las que explica T3, así que algo estaría quitando filas sin regla. Si diera 30, T3 habría quitado menos repetidas de lo esperado, o el bruto habría cambiado con una nueva extracción.
2. Hiciste fallar a propósito el control de unicidad cambiando `id_orden` por `tipo_mantenimiento`, y dio 1349 con REVISAR. ¿Qué te dice ese número y qué harías si el control diera REVISAR de verdad, con tu llave correcta, el día que llegue una nueva extracción?
   Respuesta: El 1349 es 1351 filas menos 2 valores distintos de `tipo_mantenimiento`: como esa columna no es llave, se repite muchísimo. Me confirma que el control sí avisa y que no da 0 siempre. Si diera REVISAR de verdad, no seguiría hasta explicarlo: miraría qué `id_orden` se repiten, si son copias exactas o cambian `fecha_registro` o `fecha_cierre`, y si T3 sigue funcionando con los datos nuevos. Luego escribiría la regla en el README, sin esconder el problema con un DISTINCT.
3. Tus datos tienen 2 órdenes correctivas con la atención antes de la solicitud (una en mayo y una en agosto). ¿Alguno de tus cuatro controles de `sql/controles.sql` las detectaría? Explica por qué sí o por qué no, y cuál control agregarías.
   Respuesta: Ninguno las detectaría. Completitud solo mira que `fecha_solicitud` no esté vacía, y en esas órdenes ambas fechas existen. Unicidad solo mira que `id_orden` no se repita, consistencia solo cuenta filas, y oportunidad solo mira la fecha más reciente. Agregaría un control que cuente las órdenes con `fecha_atencion` menor que `fecha_solicitud`, con esperado 2, que es lo que dice mi README. Si mañana llegara una tercera, daría REVISAR.

### Mi conclusión (S8)

**Población y periodo:** órdenes de mantenimiento correctivo del Hospital Monteverde (datos sintéticos), con `fecha_atencion` y sin tiempos negativos: 481 órdenes de mayo a octubre de 2026. Periodos completos: mayo a octubre (cada mes va del día 1 al último). Noviembre queda fuera porque llega del 2 al 18 (corte de la extracción del 19). Unidad: horas entre la solicitud y la atención.

**Hallazgo 1 (`sql/hallazgo_1.sql`):** en las órdenes correctivas del Hospital Monteverde, de mayo a octubre de 2026, la mediana del tiempo de respuesta estuvo entre 4,0 y 4,8 horas en cinco de los seis meses. En julio la mediana fue 7,4 h, pero el promedio subió a 93,7 h y el percentil 90 a 453,1 h, frente a un percentil 90 de entre 22,2 y 30,5 h en los demás meses.

| Mes | Órdenes | Promedio (h) | Mediana (h) | Percentil 90 (h) | Más de 48 h |
|---|---|---|---|---|---|
| 2026-05 | 82 | 10.4 | 4.2 | 24.1 | 1 |
| 2026-06 | 83 | 10.5 | 4.0 | 22.2 | 3 |
| 2026-07 | 70 | 93.7 | 7.4 | 453.1 | 11 |
| 2026-08 | 76 | 13.4 | 4.8 | 30.5 | 3 |
| 2026-09 | 88 | 8.8 | 4.0 | 24.0 | 1 |
| 2026-10 | 82 | 10.1 | 4.1 | 23.6 | 3 |

La mediana de julio da 7,4 aquí y 7,3 en «Mi indicador (S6)»: aquí se calcula exacta (`PERCENTILE_CONT`) y allá era aproximada (`APPROX_QUANTILES`).

**Hallazgo 2 (`sql/hallazgo_2.sql`):** en julio de 2026, 11 de 70 órdenes correctivas (15,7 %; intervalo de 95 %: 7,2 a 24,2) se atendieron después de 48 horas, frente a 11 de 411 en mayo, junio, agosto, septiembre y octubre juntos (2,7 %; intervalo de 95 %: 1,1 a 4,2).

**¿Cuánto confiar?** Mi indicador es un tiempo con valores extremos. Usé la mediana y el percentil 90 además del promedio (método C), porque unas pocas órdenes muy lentas inflan el promedio. Para saber si julio fue distinto de verdad, usé la proporción de órdenes atendidas después de 48 horas con su intervalo de 95 % (método B). Resultado: los intervalos no se tocan (7,2 a 24,2 frente a 1,1 a 4,2), así que la diferencia es más que el azar. Cada grupo tiene 11 casos, apenas por encima del mínimo de 10 que pide la fórmula.

**Lo que no dice:**
- Por qué julio tuvo más órdenes lentas. No sabemos si esas 11 comparten servicio, equipo, ejecutor o una acumulación de pendientes.
- Qué equipos críticos (glucómetros, bombas de infusión, máquinas de gases) fallan más o se atienden más lento: el indicador no separa por tipo de equipo, porque falta preparar la tabla de equipos.
- Si la mediana de julio (7,4 h) es distinta de la de los otros meses (4,0 a 4,8 h) más allá del azar: no se probó.
- Si julio se repite cada año: solo hay seis meses completos de datos.
- Noviembre (incompleto), las 12 correctivas sin `fecha_atencion` y las 2 con la atención antes de la solicitud quedan fuera.
- Son datos sintéticos: las conclusiones no valen para un hospital real.

**Conclusión (versión 1):** En el Hospital Monteverde, julio fue el peor mes: los equipos tardaron mucho más en ser atendidos, con un promedio de 93,7 horas frente a unas 10 en los demás meses, probablemente por una acumulación de pendientes.

**Qué exageraba la versión 1:**
- «El Hospital Monteverde» y «los equipos»: solo son las órdenes correctivas que tienen fecha de atención.
- «Tardaron mucho más»: lo que se disparó fueron unas pocas órdenes muy lentas; la mayoría se atendió en horas.
- «Un promedio de 93,7 horas»: el promedio solo, con valores extremos, engaña.
- «Probablemente por una acumulación de pendientes»: es una causa que los datos no muestran.

**Conclusión (versión 2):** En las órdenes correctivas del Hospital Monteverde (datos sintéticos), entre mayo y octubre de 2026, la mediana del tiempo de respuesta estuvo entre 4,0 y 4,8 horas en cinco de los seis meses. En julio, la proporción de órdenes atendidas después de 48 horas fue 15,7 % (intervalo de 95 %: 7,2 a 24,2), frente a 2,7 % en los otros cinco meses juntos (1,1 a 4,2): una diferencia mayor que la que da el azar. El cambio se concentra en las órdenes más lentas: el percentil 90 de julio fue 453,1 horas, frente a entre 22,2 y 30,5 en los demás meses. La mediana de julio (7,4 h) también fue mayor, pero no probamos si esa diferencia es más que el azar. No dice por qué pasó, qué equipos fueron ni si se repite cada año.

**Recomendación:** Para quien coordina el mantenimiento, seguir cada mes la proporción de órdenes correctivas atendidas después de 48 horas, junto con la mediana, y no solo el promedio, porque en julio 11 de 70 órdenes pasaron de 48 horas y llevaron el promedio a 93,7 horas, mientras la mitad de las órdenes se atendió en menos de 7,4 horas. Antes de decidir qué equipos priorizar, revisar qué tienen en común esas 11 órdenes de julio (servicio, equipo, ejecutor y causa) y cruzar las órdenes con la tabla de equipos para saber cuáles son glucómetros, bombas de infusión o máquinas de gases.

### Mi consulta en 3 respuestas (S8)
Consulta: sql/hallazgo_1.sql
1. Para el hallazgo 1 usaste la mediana y el percentil 90, y para el hallazgo 2 una proporción con intervalo de 95 %. ¿Por qué no bastaba con comparar el promedio de julio (93,7 h) con el de los otros meses, y por qué hace falta medir el azar si tienes todas las órdenes del periodo?
   Respuesta: No bastaba con el promedio porque unas pocas órdenes muy lentas lo inflan. En julio, 11 de 70 órdenes pasaron de 48 horas y el percentil 90 llegó a 453,1 h; eso subió el promedio a 93,7 h, aunque la mitad de las órdenes se atendió en menos de 7,4 h. Si solo miráramos el promedio, concluiríamos que todo julio fue lento, y no fue así: por eso reportamos también la mediana y el percentil 90. Hace falta medir el azar porque, aunque tengamos todas las órdenes, el número de órdenes lentas cambia de un mes a otro sin que nada haya cambiado en el hospital, como cuando una moneda no da siempre el mismo número de caras. El intervalo de 95 % dice cuánto puede moverse esa proporción por azar. Como el de julio (7,2 % a 24,2 %) no se toca con el del resto (1,1 % a 4,2 %), la diferencia es más grande que lo que el azar explicaría.
2. Tu conclusión habla de las órdenes correctivas de mayo a octubre de 2026. ¿Por qué no puedes decir «en julio el hospital se vuelve más lento» ni «julio fue lento por una acumulación de pendientes», y qué dato necesitarías para afirmar cada una?
   Respuesta: «En julio el hospital se vuelve más lento» generaliza de tres formas. Habla del hospital, cuando solo medimos las órdenes correctivas con fecha de atención. Dice «se vuelve», como si pasara cada julio, y solo tenemos un julio en seis meses completos de datos. Y dice «más lento», cuando lo que se disparó fue un grupo de órdenes muy demoradas: la mediana subió de unas 4 h a 7,4 h, pero no probamos si ese cambio es más que el azar. Para afirmarlo necesitaríamos datos de varios años, para ver si julio se repite, y una prueba sobre la mediana. «Julio fue lento por una acumulación de pendientes» explica una causa sin datos que la muestren. Para afirmarlo necesitaríamos contar cuántas órdenes seguían abiertas cada día de julio frente a los otros meses (se puede calcular con fecha_solicitud y fecha_atencion) y ver si las 11 órdenes lentas llegaron cuando había más pendientes. Mientras tanto, lo que corresponde es revisar esas 11 órdenes por separado.
3. Recomiendas vigilar cada mes el % de órdenes correctivas atendidas después de 48 horas. Antes de que el coordinador use eso para decidir qué equipos atender primero, ¿qué tendría que verificar sobre las 11 órdenes lentas de julio y con qué tabla lo cruzarías?
   Respuesta: Tendría que verificar qué tienen en común las 11 órdenes lentas de julio: si son del mismo servicio (servicio_reporta), del mismo tipo de ejecutor o responsable (tipo_ejecutor, responsable; por ejemplo, un proveedor externo), si comparten la falla o la causa (falla_reportada, causa), qué prioridad tenían y si el equipo quedó fuera de servicio (equipo_fuera_servicio). Esas columnas están en staging.stg_ordenes, porque el hecho solo guarda 7 columnas. Para saber si son equipos críticos (glucómetros, bombas de infusión o máquinas de gases), cruzaría id_equipo con el inventario, bruto.equipos. Antes de confiar en ese cruce contaría cuántas órdenes no encuentran su equipo, porque perfil.py mostró que algunos id_equipo de las órdenes vienen en un formato distinto al del inventario. También verificaría que las demoras sean reales y no un error de registro, por ejemplo una fecha de atención anotada tarde en la planilla (canal_registro).
