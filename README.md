## 📊 Estado Completo del Proyecto DW Mundial (2010–2026)

**Última actualización:** 13/12/2026

---

### 🏗️ 1. Infraestructura, Portabilidad y Arquitectura Base
- **Motor:** Docker + PostgreSQL 16 (`dw_mundial_pg` | BD: `mundial` | Usuario: `bi_user`).
- **Portabilidad y Ejecución Automatizada (`pentaho_etl/`):**
  - Todos los ficheros `.ktr` utilizan rutas relativas (`${Internal.Entry.Current.Directory}/../datos_origen/...`), funcionando sin cambios tanto en **Linux (Fedora)** como en **Windows**.
  - Scripts de ejecución automatizada: `pentaho_etl/run_etl.sh` (Linux, con autodetección y caché de `pan.sh` en `.pentaho_env`) y `pentaho_etl/run_etl.bat` (Windows).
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

### ✅ 3. Fase Data Warehouse y Homologación Completada (`meta` y `dw`)

#### A. Homologación y Tablas Puente (`pentaho_etl/t_meta_xref.ktr`)
- Pobladas las tablas puente (`meta.xref_seleccion`, `meta.xref_estadio`, `meta.xref_partido`, `meta.xref_arbitro` y `meta.xref_jugador`), unificando claves naturales entre *Fjelstul* (2010–2022), *OpenFootball* (2026), *StatsBomb*, *FIFA TC 2026* y las referencias manuales (`ref_*`).

#### B. Dimensiones Estáticas y Dinámicas (`pentaho_etl/t_dw_dimensiones.ktr` + DDL)
- **Dimensiones estáticas precargadas:** `dw.d_fecha` (6.209), `dw.d_hora` (1.441), `dw.d_minuto` (181), `dw.d_fase` (7), `dw.d_tipo_gol` (3), `dw.d_tipo_tarjeta` (3).
- **Dimensiones dinámicas cargadas:**
  - `dw.d_torneo`: 5 ediciones completas (Sudáfrica 2010, Brasil 2014, Rusia 2018, Catar 2022 y Norteamérica 2026).
  - `dw.d_seleccion`: **SCD Tipo 2** implementada con control histórico (`fecha_inicio_validez`, `fecha_fin_validez`, `es_version_actual`, `num_version`).
  - `dw.d_estadio`, `dw.d_arbitro` y `dw.d_jugador`: catálogo completo con registros comodín (`-1`) preservados para integridad referencial.
  - **Mini-dimensiones degeneradas:** `dw.d_contexto_partido` y `dw.d_resultado`.

#### C. Tablas de Hechos de Partido y Participación (`pentaho_etl/t_dw_hechos_partido.ktr`)
Ejecución secuencial controlada mediante pasos de sincronización (*Block this step until steps finish*):
| Tabla `dw` | Filas cargadas | Validaciones y cuadres verificados |
| :--- | :---: | :--- |
| `dw.f_partido` | **360** | 64 partidos/edición (2010–2022) + 104 (2026); `0` claves `-1` en selecciones, estadios o árbitros. |
| `dw.f_equipo_partido` | **720** | 2 filas por partido (local/visitante), puntos de grupo, prórrogas, penaltis y disciplina. |
| `dw.f_participacion` | **176** | 32 selecciones/edición (2010–2022) + 48 (2026); podios 2010–2026 y **965 goles totales** cuadrados al 100 % entre las 3 tablas. |

#### D. Tablas de Hechos de Eventos (`pentaho_etl/t_dw_hechos_eventos.ktr`)
| Tabla `dw` | Estado | Contenido cargado |
| :--- | :---: | :--- |
| `dw.f_gol` | ✅ Cargada | Goles reglamentarios, prórroga, penalti y propia puerta cruzados por partido, selección, jugador y minuto. |
| `dw.f_tarjeta` | ✅ Cargada | Tarjetas amarillas, segundas amarillas y rojas directas por partido, selección, jugador, árbitro y minuto. |
| `dw.f_penalti_tanda` | ✅ Cargada | Lanzamientos individuales de todas las tandas de penaltis (orden, lanzador, portero y desenlace). |

---

### 🚦 4. Siguientes Pasos (Cierre del Proyecto)

1. **Auditoría de Calidad y Cierre de Lote (`pentaho_etl/t_meta_dq.ktr`):**
   - Ejecutar las **27 reglas de calidad** definidas en `meta.dq_regla` sobre las tablas finales de `dw` y volcar los resultados en `meta.dq_resultado`.
   - Actualizar el estado de ejecución y los totales procesados en `meta.etl_lote` (`id_lote = 1` $\rightarrow$ `FINALIZADO_OK`).
2. **Orquestación Maestro (`pentaho_etl/j_etl_mundial_master.kjb` / `run_etl.*`):**
   - Encadenar de extremo a extremo el flujo completo: `Staging` $\rightarrow$ `t_meta_xref` $\rightarrow$ `t_dw_dimensiones` $\rightarrow$ `t_dw_hechos_partido` $\rightarrow$ `t_dw_hechos_eventos` $\rightarrow$ `t_meta_dq`.
3. **Capa Analítica, Minería y Visualización BI:**
   - Validar la vista de minería `dw.v_mineria_partido` con los datos ya poblados.
   - Conectar la herramienta de visualización (Power BI / Metabase / Superset) al esquema `dw` para construir los cuadros de mando ejecutivos (evolución histórica 2010–2026, rendimiento por confederación, disciplina, impacto del ranking FIFA y métricas del formato ampliado de 48 selecciones).