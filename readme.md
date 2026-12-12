## 📊 Estado Actual del Proyecto (Handoff / Continuación)

**Última actualización:** 12/12/2026

### ✅ 1. Lo que ya está completado y validado
* **Infraestructura Docker + PostgreSQL 16:** Contenedor `dw_mundial_pg` levantado y operativo (`BD: mundial`, `Usuario: bi_user`).
* **Esquemas y DDL:** Creadas todas las tablas de `stg` (en formato `TEXT` crudo siguiendo estrategia ELT), el control de lotes (`etl_lote` inicializado con `_id_lote = 1`) y las 19 tablas del modelo dimensional en el esquema `dw`.
* **ETL 1 - Tablas de Referencia (`t_stg_referencias.ktr`):** Ejecutada y verificada en PostgreSQL.
  * `stg.ref_seleccion`: **4 filas**
  * `stg.ref_estadio_torneo`: **58 filas**
  * `stg.ref_asistencia_historica`: **128 filas**
* **ETL 2 - Dataset Histórico Fjelstul (`t_stg_fjelstul.ktr`):** Implementados los 16 flujos paralelos en Pentaho Spoon, ejecutados y verificados con `COUNT(*)` y `_id_lote = 1` en todas las tablas:
  * `stg.fjelstul_bookings` (3.178) | `stg.fjelstul_confederations` (6) | `stg.fjelstul_goals` (3.637)
  * `stg.fjelstul_group_standings` (626) | `stg.fjelstul_host_countries` (31) | `stg.fjelstul_matches` (1.248)
  * `stg.fjelstul_penalty_kicks` (396) | `stg.fjelstul_players` (10.401) | `stg.fjelstul_qualified_teams` (625)
  * `stg.fjelstul_referee_appearances` (1.248) | `stg.fjelstul_referees` (493) | `stg.fjelstul_squads` (13.843)
  * `stg.fjelstul_stadiums` (240) | `stg.fjelstul_team_appearances` (2.496) | `stg.fjelstul_teams` (88)
  * `stg.fjelstul_tournaments` (30)

---

### ⏳ 2. Pendiente para la siguiente sesión
1. **Ingesta de CSV restantes (`t_stg_csv_extra.ktr`):**
   * Cargar el CSV del **Ranking FIFA** y los **3 CSV de FIFA Training Centre / Alamy (2026)** a sus respectivas tablas en `stg`.
2. **Ingesta de fuentes JSON:**
   * Cargar los **8 ficheros JSON de `openfootball`** en `stg`.
   * Cargar los **128 ficheros JSON de eventos de `StatsBomb`** (filtrando por los `match_id` correspondientes) en `stg`.
3. **Transformación `stg` ➔ `dw`:**
   * Limpieza, casteo de tipos (`DATE`, `INTEGER`, `NUMERIC`), manejo de valores `NA`/nulos y carga de dimensiones y tablas de hechos en el esquema `dw`.

---

### 🛠️ Notas técnicas importantes para tocar Pentaho (Spoon)
* **Regla de tipos en `stg`:** En todos los pasos `CSV file input`, poner **todas las columnas como `String`** (y borrar `Format`, `Length` y `Precision`) para evitar fallos con valores `"NA"` o fechas parciales. El único `Integer` es `_id_lote` (añadido con el paso *Añadir constantes* con valor `1`).
* **Conexión BD:** La conexión `PG_Mundial` está compartida en las transformaciones (`localhost:5432`, BD `mundial`, usuario `bi_user`).
* **Salidas a tabla:** Mantener marcado **Vaciar tabla (Truncate)** en los pasos `Salida Tabla` para permitir re-ejecuciones limpias sin duplicar filas.