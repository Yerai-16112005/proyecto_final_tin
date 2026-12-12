## 📊 Estado Completo del Proyecto DW Mundial (2010–2026)

**Última actualización:** 12/12/2026

---

### 🏗️ 1. Infraestructura y Arquitectura Base
- **Motor:** Docker + PostgreSQL 16 (`dw_mundial_pg` | BD: `mundial` | Usuario: `bi_user`).
- **DDL (`initdb/01_dw_mundial_ddl_2010_2026.sql`):**
  - Esquema `meta`: tabla de auditoría `meta.etl_lote` inicializada con `id_lote = 1`.
  - Esquema `stg`: **30 tablas** creadas (23 cargadas, 7 pendientes). Ampliadas a `VARCHAR(100)` las columnas `stg.fifa26_remate.des_resultado` y `stg.fifa26_partido.des_penaltis`.
  - Esquema `dw`: **19 tablas** del modelo dimensional (dimensiones y hechos) creadas y vacías, listas para la fase `stg` $\rightarrow$ `dw`.

---

### ✅ 2. Lo que YA está metido en `stg` (23 de 30 tablas)

#### A. Tablas de Referencia — Excel (`pentaho_etl/t_stg_referencias.ktr`)
| Tabla `stg` | Filas cargadas | Estado |
| :--- | :---: | :---: |
| `stg.ref_seleccion` | 4 | ✅ Cargada |
| `stg.ref_estadio_torneo` | 58 | ✅ Cargada |
| `stg.ref_asistencia_historica` | 128 | ✅ Cargada |

#### B. Dataset Histórico Fjelstul — CSV (`pentaho_etl/t_stg_fjelstul.ktr`)
| Tabla `stg` | Filas cargadas | Tabla `stg` | Filas cargadas |
| :--- | :---: | :--- | :---: |
| `stg.fjelstul_bookings` | 3.178 | `stg.fjelstul_qualified_teams` | 625 |
| `stg.fjelstul_confederations` | 6 | `stg.fjelstul_referee_appearances` | 1.248 |
| `stg.fjelstul_goals` | 3.637 | `stg.fjelstul_referees` | 493 |
| `stg.fjelstul_group_standings` | 626 | `stg.fjelstul_squads` | 13.843 |
| `stg.fjelstul_host_countries` | 31 | `stg.fjelstul_stadiums` | 240 |
| `stg.fjelstul_matches` | 1.248 | `stg.fjelstul_team_appearances` | 2.496 |
| `stg.fjelstul_penalty_kicks` | 396 | `stg.fjelstul_teams` | 88 |
| `stg.fjelstul_players` | 10.401 | `stg.fjelstul_tournaments` | 30 |

#### C. CSV Extra: Mundial 2026 Alamy + Ranking FIFA (`pentaho_etl/t_stg_csv_extra.ktr`)
| Tabla `stg` | Filas cargadas | Observaciones técnicas |
| :--- | :---: | :--- |
| `stg.fifa26_partido` | 104 | 104 partidos del Mundial 2026 cargados |
| `stg.fifa26_remate` | 2.571 | Disparos a puerta / intentos cargados |
| `stg.fifa26_estadistica_equipo` | 3.432 | Métricas por equipo y partido cargadas |
| `stg.ranking_fifa` | 13.128 | Deduplicada por `(fecha_ranking, des_pais)` (`Sort` + `Unique rows`) |

---

### ⏳ 3. Lo que FALTA por meter y desarrollar

#### A. Ingesta JSON pendiente en `stg` (7 tablas)
1. **OpenFootball (`pentaho_etl/t_stg_openfootball.ktr`):**
   - Leer los **8 ficheros JSON** (`datos_origen/openfootball/...`) con *JSON input* en Pentaho Spoon y poblar las **5 tablas**:
     - `stg.of_partido`
     - `stg.of_alineacion`
     - `stg.of_gol`
     - `stg.of_penalti`
     - `stg.of_tarjeta`
2. **StatsBomb (`pentaho_etl/t_stg_statsbomb.ktr`):**
   - Leer los ficheros de competiciones/partidos y los **128 ficheros JSON de eventos** (`datos_origen/statsbomb/...`, filtrando por los `match_id` del Mundial) y poblar las **2 tablas**:
     - `stg.sb_partido`
     - `stg.sb_evento`

#### B. Carga del Data Warehouse `stg` $\rightarrow$ `dw` (`pentaho_etl/t_dw_*.ktr`)
- Transformar, limpiar y cargar las **19 tablas del esquema `dw`**:
  1. Limpieza de valores `"NA"` / vacíos y casteo explícito de tipos (`DATE`, `INTEGER`, `NUMERIC`).
  2. Normalización de claves naturales entre fuentes (códigos de selección FIFA/ISO, nombres de estadios, torneos y jugadores).
  3. Carga secuencial: primero todas las **dimensiones (`dw.dim_*`)** y después todas las **tablas de hechos (`dw.fact_*`)**.
  4. Actualización del estado de cierre del lote en `meta.etl_lote`.
