## 📊 Estado Completo del Proyecto DW Mundial (2010–2026)

**Última actualización:** 13/12/2026

---

### 🏗️ 1. Infraestructura, Portabilidad y Arquitectura Base
- **Motor:** Docker + PostgreSQL 16 (`dw_mundial_pg` | BD: `mundial` | Usuario: `bi_user`).
- **Portabilidad y Ejecución Automatizada (`pentaho_etl/`):**
  - Todos los ficheros `.ktr` utilizan rutas relativas (`${Internal.Entry.Current.Directory}/../datos_origen/...`), funcionando sin cambios tanto en **Linux (Fedora)** como en **Windows**.
  - Script de ejecución masiva de Staging: `pentaho_etl/run_etl.sh` (Linux, con autodetección y caché de `pan.sh` en `.pentaho_env`) y `pentaho_etl/run_etl.bat` (Windows).
- **DDL (`initdb/01_dw_mundial_ddl_2010_2026.sql`):**
  - Esquema `meta`: **12 tablas** de gobierno y auditoría (`meta.etl_lote` inicializada con `id_lote = 1`, `meta.etl_fuente` con 6 fuentes, `meta.cfg_parametro` con 6 parámetros y `meta.dq_regla` con 27 reglas de calidad).
  - Esquema `stg`: **30 tablas** creadas y **100 % cargadas** (526.271 registros totales en staging).
  - Esquema `dw`: **19 tablas** del modelo dimensional (13 dimensiones + 6 tablas de hechos) y 1 vista de minería (`dw.v_mineria_partido`).

---

### ✅ 2. Fase Staging Completada (`stg` — 30 de 30 tablas cargadas)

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

#### D. Ingesta JSON: OpenFootball y StatsBomb (`t_stg_openfootball.ktr` y `t_stg_statsbomb.ktr`)
| Tabla `stg` | Filas cargadas | Observaciones técnicas |
| :--- | :---: | :--- |
| `stg.of_partido` | 360 | 5 ediciones completas (2010, 2014, 2018, 2022 y 2026) |
| `stg.of_alineacion` | 7.073 | Titulares y suplentes extraídos de los JSON de OpenFootball |
| `stg.of_gol` | 820 | Goles, minutos y tipo de gol |
| `stg.of_penalti` | 120 | Lanzamientos de tandas de penaltis |
| `stg.of_tarjeta` | 731 | Tarjetas amarillas, segundas amarillas y rojas |
| `stg.sb_partido` | 128 | 64 partidos de Rusia 2018 + 64 partidos de Catar 2022 |
| `stg.sb_evento` | 462.462 | Eventos detallados de los 128 partidos (`js_eventos` + `Select values`) |

---

### 🔄 3. Estado Actual de `dw` y `meta`

#### Precargado por el DDL inicial
- **Dimensiones estáticas completas:** `dw.d_fecha` (6.209), `dw.d_hora` (1.441), `dw.d_minuto` (181), `dw.d_fase` (7), `dw.d_tipo_gol` (3), `dw.d_tipo_tarjeta` (3).
- **Registros comodín (`-1`):** `dw.d_arbitro` (`id_arbitro = -1`) y `dw.d_jugador` (`id_jugador = -1`).

#### ⏳ Pendiente de desarrollar (`stg` $\rightarrow$ `dw` y `meta`)
1. **Homologación y Tablas Puente (`pentaho_etl/t_meta_xref.ktr`):**
   - Poblar `meta.xref_seleccion`, `meta.xref_estadio`, `meta.xref_partido`, `meta.xref_arbitro` y `meta.xref_jugador` unificando claves entre *Fjelstul*, *OpenFootball*, *StatsBomb*, *FIFA TC 2026* y los Excel manuales (`ref_*`).
2. **Carga de Dimensiones Dinámicas (`pentaho_etl/t_dw_dimensiones.ktr`):**
   - `dw.d_torneo` (ediciones 2010–2026).
   - `dw.d_seleccion` (implementando **SCD Tipo 2** con `fecha_inicio_validez`, `fecha_fin_validez`, `es_version_actual` y `num_version`).
   - `dw.d_estadio`, `dw.d_arbitro` y `dw.d_jugador` (conservando `id = -1`).
   - Mini-dimensiones degeneradas: `dw.d_contexto_partido` y `dw.d_resultado`.
3. **Carga de Tablas de Hechos (`pentaho_etl/t_dw_hechos_*.ktr`):**
   - `dw.f_partido` (360 partidos), `dw.f_equipo_partido` (720 registros), `dw.f_gol`, `dw.f_tarjeta`, `dw.f_penalti_tanda` y `dw.f_participacion`.
4. **Auditoría de Calidad y Cierre de Lote (`pentaho_etl/t_meta_dq.ktr`):**
   - Evaluar las 27 reglas de `meta.dq_regla` registrando resultados en `meta.dq_resultado` y actualizando el estado del lote en `meta.etl_lote`.
