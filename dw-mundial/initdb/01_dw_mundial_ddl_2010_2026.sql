\set ON_ERROR_STOP on

-- ============================================================================
--  DW "Mundial FIFA 2026 vs. histórico"  ·  Pentaho (PDI + Mondrian)  ·  PostgreSQL 14+
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS stg;
CREATE SCHEMA IF NOT EXISTS meta;
CREATE SCHEMA IF NOT EXISTS dw;

-- ============================================================================
--  1. META: control de cargas, calidad y tablas de traducción de identificadores
-- ============================================================================

CREATE TABLE meta.etl_lote (
  id_lote            SERIAL PRIMARY KEY,
  des_job            VARCHAR(80) NOT NULL,
  tipo_carga         VARCHAR(12) NOT NULL CHECK (tipo_carga IN ('COMPLETA','INCREMENTAL')),
  fecha_inicio       TIMESTAMP   NOT NULL DEFAULT now(),
  fecha_fin          TIMESTAMP,
  des_estado         VARCHAR(12) NOT NULL DEFAULT 'EN_CURSO' CHECK (des_estado IN ('EN_CURSO','OK','ADVERTENCIA','ERROR')),
  num_filas_leidas   INTEGER NOT NULL DEFAULT 0,
  num_filas_cargadas INTEGER NOT NULL DEFAULT 0,
  num_filas_rechazadas INTEGER NOT NULL DEFAULT 0,
  des_observaciones  VARCHAR(400)
);

CREATE TABLE meta.etl_fuente (
  cod_fuente   VARCHAR(20) PRIMARY KEY,
  des_fuente   VARCHAR(120) NOT NULL,
  des_formato  VARCHAR(20)  NOT NULL,
  url_origen   VARCHAR(300),
  des_licencia VARCHAR(80)
);

CREATE TABLE meta.etl_descarga (
  id_descarga        SERIAL PRIMARY KEY,
  cod_fuente         VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  id_lote            INTEGER REFERENCES meta.etl_lote,
  des_recurso        VARCHAR(200) NOT NULL,
  fecha_descarga     TIMESTAMP NOT NULL DEFAULT now(),
  http_etag          VARCHAR(100),
  http_last_modified VARCHAR(60),
  num_bytes          BIGINT,
  hash_sha256        CHAR(64),
  num_filas          INTEGER,
  es_hay_cambios     BOOLEAN
);

CREATE TABLE meta.etl_rechazo (
  id_rechazo         SERIAL PRIMARY KEY,
  id_lote            INTEGER REFERENCES meta.etl_lote,
  des_transformacion VARCHAR(80) NOT NULL,
  des_tabla_destino  VARCHAR(60),
  cod_regla          VARCHAR(10),
  des_motivo         VARCHAR(300) NOT NULL,
  des_registro       TEXT,
  fecha_rechazo      TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE meta.dq_regla (
  cod_regla      VARCHAR(10) PRIMARY KEY,
  des_regla      VARCHAR(300) NOT NULL,
  des_capa       VARCHAR(10)  NOT NULL CHECK (des_capa IN ('ORIGEN','STAGING','DW','CRUZADA')),
  des_severidad  VARCHAR(10)  NOT NULL CHECK (des_severidad IN ('BLOQUEANTE','AVISO'))
);

CREATE TABLE meta.dq_resultado (
  id_resultado        SERIAL PRIMARY KEY,
  id_lote             INTEGER NOT NULL REFERENCES meta.etl_lote,
  cod_regla           VARCHAR(10) NOT NULL REFERENCES meta.dq_regla,
  num_filas_evaluadas INTEGER,
  num_filas_error     INTEGER NOT NULL DEFAULT 0,
  es_superada         BOOLEAN NOT NULL,
  fecha_ejecucion     TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE meta.cfg_parametro (
  cod_parametro  VARCHAR(40) PRIMARY KEY,
  des_valor      VARCHAR(40) NOT NULL,
  des_parametro  VARCHAR(200)
);

CREATE TABLE meta.xref_seleccion (
  id_xref          SERIAL PRIMARY KEY,
  cod_fuente       VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  des_clave_origen VARCHAR(80) NOT NULL,
  id_seleccion_nk  VARCHAR(10) NOT NULL,
  des_metodo       VARCHAR(12) NOT NULL DEFAULT 'MANUAL' CHECK (des_metodo IN ('MANUAL','EXACTO','NORMALIZADO','DIFUSO')),
  es_revisado      BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (cod_fuente, des_clave_origen)
);

CREATE TABLE meta.xref_estadio (
  id_xref          SERIAL PRIMARY KEY,
  cod_fuente       VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  des_clave_origen VARCHAR(120) NOT NULL,
  id_estadio_nk    VARCHAR(10) NOT NULL,
  des_metodo       VARCHAR(12) NOT NULL DEFAULT 'MANUAL' CHECK (des_metodo IN ('MANUAL','EXACTO','NORMALIZADO','DIFUSO')),
  es_revisado      BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (cod_fuente, des_clave_origen)
);

CREATE TABLE meta.xref_jugador (
  id_xref          SERIAL PRIMARY KEY,
  cod_fuente       VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  des_clave_origen VARCHAR(120) NOT NULL,
  id_jugador_nk    VARCHAR(60) NOT NULL,
  des_metodo       VARCHAR(12) NOT NULL CHECK (des_metodo IN ('EXACTO','NORMALIZADO','DIFUSO','MANUAL','NUEVO')),
  num_similitud    NUMERIC(4,3),
  es_revisado      BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (cod_fuente, des_clave_origen)
);

CREATE TABLE meta.xref_arbitro (
  id_xref          SERIAL PRIMARY KEY,
  cod_fuente       VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  des_clave_origen VARCHAR(120) NOT NULL,
  id_arbitro_nk    VARCHAR(60) NOT NULL,
  des_metodo       VARCHAR(12) NOT NULL CHECK (des_metodo IN ('EXACTO','NORMALIZADO','DIFUSO','MANUAL','NUEVO')),
  UNIQUE (cod_fuente, des_clave_origen)
);

CREATE TABLE meta.xref_partido (
  id_partido_nk    VARCHAR(12) NOT NULL,
  cod_fuente       VARCHAR(20) NOT NULL REFERENCES meta.etl_fuente,
  des_clave_origen VARCHAR(80) NOT NULL,
  PRIMARY KEY (cod_fuente, des_clave_origen)
);

-- ============================================================================
--  2. STG: staging (aterrizaje)
-- ============================================================================

CREATE TABLE stg.fjelstul_tournaments (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, year TEXT, start_date TEXT, end_date TEXT,
  host_country TEXT, winner TEXT, host_won TEXT, count_teams TEXT, group_stage TEXT, second_group_stage TEXT,
  final_round TEXT, round_of_16 TEXT, quarter_finals TEXT, semi_finals TEXT, third_place_match TEXT, final TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_confederations (
  key_id TEXT, confederation_id TEXT, confederation_name TEXT, confederation_code TEXT, confederation_wikipedia_link TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_teams (
  key_id TEXT, team_id TEXT, team_name TEXT, team_code TEXT, mens_team TEXT, womens_team TEXT,
  federation_name TEXT, region_name TEXT, confederation_id TEXT, confederation_name TEXT, confederation_code TEXT,
  mens_team_wikipedia_link TEXT, womens_team_wikipedia_link TEXT, federation_wikipedia_link TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_stadiums (
  key_id TEXT, stadium_id TEXT, stadium_name TEXT, city_name TEXT, country_name TEXT, stadium_capacity TEXT,
  stadium_wikipedia_link TEXT, city_wikipedia_link TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_matches (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT, stage_name TEXT,
  group_name TEXT, group_stage TEXT, knockout_stage TEXT, replayed TEXT, replay TEXT, match_date TEXT, match_time TEXT,
  stadium_id TEXT, stadium_name TEXT, city_name TEXT, country_name TEXT, home_team_id TEXT, home_team_name TEXT,
  home_team_code TEXT, away_team_id TEXT, away_team_name TEXT, away_team_code TEXT, score TEXT, home_team_score TEXT,
  away_team_score TEXT, home_team_score_margin TEXT, away_team_score_margin TEXT, extra_time TEXT, penalty_shootout TEXT,
  score_penalties TEXT, home_team_score_penalties TEXT, away_team_score_penalties TEXT, result TEXT,
  home_team_win TEXT, away_team_win TEXT, draw TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_team_appearances (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT, stage_name TEXT,
  group_name TEXT, group_stage TEXT, knockout_stage TEXT, replayed TEXT, replay TEXT, match_date TEXT, match_time TEXT,
  stadium_id TEXT, stadium_name TEXT, city_name TEXT, country_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT,
  opponent_id TEXT, opponent_name TEXT, opponent_code TEXT, home_team TEXT, away_team TEXT, goals_for TEXT,
  goals_against TEXT, goal_differential TEXT, extra_time TEXT, penalty_shootout TEXT, penalties_for TEXT,
  penalties_against TEXT, result TEXT, win TEXT, lose TEXT, draw TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_goals (
  key_id TEXT, goal_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT,
  match_date TEXT, stage_name TEXT, group_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT, home_team TEXT,
  away_team TEXT, player_id TEXT, family_name TEXT, given_name TEXT, shirt_number TEXT, player_team_id TEXT,
  player_team_name TEXT, player_team_code TEXT, minute_label TEXT, minute_regulation TEXT, minute_stoppage TEXT,
  match_period TEXT, own_goal TEXT, penalty TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_bookings (
  key_id TEXT, booking_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT,
  match_date TEXT, stage_name TEXT, group_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT, home_team TEXT,
  away_team TEXT, player_id TEXT, family_name TEXT, given_name TEXT, shirt_number TEXT, minute_label TEXT,
  minute_regulation TEXT, minute_stoppage TEXT, match_period TEXT, yellow_card TEXT, red_card TEXT,
  second_yellow_card TEXT, sending_off TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_penalty_kicks (
  key_id TEXT, penalty_kick_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT,
  match_date TEXT, stage_name TEXT, group_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT, home_team TEXT,
  away_team TEXT, player_id TEXT, family_name TEXT, given_name TEXT, shirt_number TEXT, converted TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_group_standings (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, stage_number TEXT, stage_name TEXT, group_name TEXT,
  position TEXT, team_id TEXT, team_name TEXT, team_code TEXT, played TEXT, wins TEXT, draws TEXT, losses TEXT,
  goals_for TEXT, goals_against TEXT, goal_difference TEXT, points TEXT, advanced TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_qualified_teams (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT,
  count_matches TEXT, performance TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_host_countries (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT, performance TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_squads (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, team_id TEXT, team_name TEXT, team_code TEXT,
  player_id TEXT, family_name TEXT, given_name TEXT, shirt_number TEXT, position_name TEXT, position_code TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_players (
  key_id TEXT, player_id TEXT, family_name TEXT, given_name TEXT, birth_date TEXT, female TEXT,
  goal_keeper TEXT, defender TEXT, midfielder TEXT, forward TEXT, count_tournaments TEXT, list_tournaments TEXT,
  player_wikipedia_link TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_referees (
  key_id TEXT, referee_id TEXT, family_name TEXT, given_name TEXT, female TEXT, country_name TEXT,
  confederation_id TEXT, confederation_name TEXT, confederation_code TEXT, referee_wikipedia_link TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fjelstul_referee_appearances (
  key_id TEXT, tournament_id TEXT, tournament_name TEXT, match_id TEXT, match_name TEXT, match_date TEXT,
  stage_name TEXT, group_name TEXT, referee_id TEXT, family_name TEXT, given_name TEXT, country_name TEXT,
  confederation_id TEXT, confederation_name TEXT, confederation_code TEXT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.of_partido (
  _clave_partido  VARCHAR(100) PRIMARY KEY,
  anyo            SMALLINT NOT NULL,
  des_ronda       VARCHAR(40),
  fecha           DATE,
  hora_local      VARCHAR(10),
  huso_horario    VARCHAR(10),
  des_equipo1     VARCHAR(60),
  des_equipo2     VARCHAR(60),
  num_ft1 SMALLINT, num_ft2 SMALLINT,
  num_ht1 SMALLINT, num_ht2 SMALLINT,
  num_et1 SMALLINT, num_et2 SMALLINT,
  num_p1  SMALLINT, num_p2  SMALLINT,
  des_estadio     VARCHAR(120),
  num_asistencia  INTEGER,
  des_arbitro     VARCHAR(80),
  cod_arbitro_pais CHAR(3),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.of_gol (
  _clave_partido VARCHAR(100) NOT NULL,
  num_lado       SMALLINT NOT NULL,
  num_orden      SMALLINT NOT NULL,
  des_jugador    VARCHAR(80) NOT NULL,
  des_minuto     VARCHAR(10) NOT NULL,
  es_penalti     BOOLEAN, es_autogol BOOLEAN,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (_clave_partido, num_lado, num_orden)
);

CREATE TABLE stg.of_tarjeta (
  _clave_partido VARCHAR(100) NOT NULL,
  num_lado       SMALLINT NOT NULL,
  num_orden      SMALLINT NOT NULL,
  des_jugador    VARCHAR(80) NOT NULL,
  des_minuto     VARCHAR(10),
  cod_tipo       VARCHAR(4) NOT NULL,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (_clave_partido, num_lado, num_orden)
);

CREATE TABLE stg.of_alineacion (
  _clave_partido VARCHAR(100) NOT NULL,
  num_lado       SMALLINT NOT NULL,
  des_jugador    VARCHAR(80) NOT NULL,
  es_titular     BOOLEAN NOT NULL,
  es_capitan     BOOLEAN,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (_clave_partido, num_lado, des_jugador)
);

CREATE TABLE stg.of_penalti (
  _clave_partido VARCHAR(100) NOT NULL,
  num_orden      SMALLINT NOT NULL,
  des_jugador    VARCHAR(80) NOT NULL,
  es_fallado     BOOLEAN NOT NULL,
  num_marcador1  SMALLINT, num_marcador2 SMALLINT,
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (_clave_partido, num_orden)
);

CREATE TABLE stg.fifa26_partido (
  id_partido_fifa VARCHAR(30) PRIMARY KEY,
  num_partido     SMALLINT NOT NULL,
  des_fecha_raw   VARCHAR(20),
  des_hora        VARCHAR(8),
  des_grupo       VARCHAR(12),
  cod_local       CHAR(3), des_local VARCHAR(60),
  cod_visitante   CHAR(3), des_visitante VARCHAR(60),
  num_goles_local SMALLINT, num_goles_visitante SMALLINT,
  des_penaltis    VARCHAR(100),
  des_estadio     VARCHAR(80),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.fifa26_estadistica_equipo (
  id_partido_fifa VARCHAR(30) NOT NULL,
  cod_equipo      VARCHAR(8) NOT NULL,
  des_metrica     VARCHAR(60) NOT NULL,
  des_valor_raw   VARCHAR(30),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (id_partido_fifa, cod_equipo, des_metrica)
);

CREATE TABLE stg.fifa26_remate (
  id_evento       VARCHAR(40) PRIMARY KEY,
  id_partido_fifa VARCHAR(30) NOT NULL,
  cod_equipo      CHAR(3) NOT NULL,
  des_jugador     VARCHAR(80),
  num_minuto      SMALLINT,
  des_resultado   VARCHAR(100),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.sb_partido (
  id_partido_sb   INTEGER PRIMARY KEY,
  anyo            SMALLINT NOT NULL,
  fecha           DATE,
  des_local       VARCHAR(60), des_visitante VARCHAR(60),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64)
);

CREATE TABLE stg.sb_evento (
  id_partido_sb   INTEGER NOT NULL,
  id_evento       VARCHAR(40) NOT NULL,
  des_tipo        VARCHAR(30) NOT NULL,
  des_equipo      VARCHAR(60) NOT NULL,
  des_equipo_posesion VARCHAR(60),
  num_minuto      SMALLINT,
  num_duracion    NUMERIC(8,3),
  des_resultado_remate VARCHAR(30),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (id_partido_sb, id_evento)
);

CREATE TABLE stg.ranking_fifa (
  fecha_ranking   DATE NOT NULL,
  des_pais        VARCHAR(60) NOT NULL,
  cod_pais        VARCHAR(8),
  num_puesto      SMALLINT NOT NULL,
  num_puntos      NUMERIC(10,2),
  _id_lote INTEGER, _fecha_carga TIMESTAMP DEFAULT now(), _hash_fila CHAR(64),
  PRIMARY KEY (fecha_ranking, des_pais)
);

CREATE TABLE stg.ref_estadio_torneo (
  anyo               SMALLINT NOT NULL,
  des_estadio_fjelstul VARCHAR(80),
  des_estadio_fifa   VARCHAR(80),
  des_estadio_comercial VARCHAR(80),
  des_ciudad         VARCHAR(60),
  des_pais           VARCHAR(60),
  num_capacidad      INTEGER,
  num_altitud_m      SMALLINT,
  num_latitud        NUMERIC(8,5),
  num_longitud       NUMERIC(8,5),
  des_huso_horario   VARCHAR(10),
  PRIMARY KEY (anyo, des_estadio_fifa)
);

CREATE TABLE stg.ref_seleccion (
  id_seleccion_nk    VARCHAR(10) PRIMARY KEY,
  cod_iso3           CHAR(3), cod_fifa CHAR(3),
  des_seleccion_en   VARCHAR(60), des_seleccion_es VARCHAR(60), des_seleccion_fifa VARCHAR(60),
  cod_confederacion  VARCHAR(8),
  des_nombre_anterior VARCHAR(60)
);

CREATE TABLE stg.ref_asistencia_historica (
  id_partido_nk      VARCHAR(12) PRIMARY KEY,
  num_asistencia     INTEGER NOT NULL,
  des_url_fuente     VARCHAR(300)
);

-- ============================================================================
--  3. DW - DIMENSIONES
-- ============================================================================

CREATE TABLE dw.d_fecha (
  id_fecha        INTEGER     PRIMARY KEY,
  fecha           DATE        NOT NULL UNIQUE,
  id_anyo         INTEGER     NOT NULL,
  id_trimestre    INTEGER     NOT NULL,
  des_trimestre   VARCHAR(3)  NOT NULL,
  id_mes          INTEGER     NOT NULL,
  num_mes         SMALLINT    NOT NULL,
  des_mes         VARCHAR(12) NOT NULL,
  num_dia_mes     SMALLINT    NOT NULL,
  num_dia_semana  SMALLINT    NOT NULL,
  des_dia_semana  VARCHAR(12) NOT NULL,
  es_fin_semana   BOOLEAN     NOT NULL,
  num_semana_iso  SMALLINT    NOT NULL
);

CREATE TABLE dw.d_hora (
  id_hora      SMALLINT    PRIMARY KEY,
  hora_hhmm    VARCHAR(5)  NOT NULL,
  num_hora     SMALLINT    NOT NULL,
  num_minuto   SMALLINT    NOT NULL,
  id_franja    SMALLINT    NOT NULL,
  des_franja   VARCHAR(10) NOT NULL
);

CREATE TABLE dw.d_minuto (
  id_minuto                SMALLINT    PRIMARY KEY,
  num_minuto_reglamentario SMALLINT    NOT NULL,
  num_minuto_anyadido      SMALLINT    NOT NULL DEFAULT 0,
  des_etiqueta             VARCHAR(10) NOT NULL,
  id_periodo               SMALLINT    NOT NULL,
  des_periodo              VARCHAR(20) NOT NULL,
  es_tiempo_anyadido       BOOLEAN     NOT NULL,
  es_prorroga              BOOLEAN     NOT NULL,
  id_tramo15               SMALLINT    NOT NULL,
  des_tramo15              VARCHAR(30) NOT NULL,
  id_tramo30               SMALLINT    NOT NULL,
  des_tramo30              VARCHAR(20) NOT NULL
);

CREATE TABLE dw.d_torneo (
  id_torneo               SERIAL      PRIMARY KEY,
  id_torneo_nk            VARCHAR(10) NOT NULL UNIQUE,
  anyo                    SMALLINT    NOT NULL UNIQUE,
  des_torneo              VARCHAR(60) NOT NULL,
  des_paises_anfitriones  VARCHAR(80) NOT NULL,
  num_paises_anfitriones  SMALLINT    NOT NULL,
  num_selecciones         SMALLINT    NOT NULL,
  des_formato             VARCHAR(20) NOT NULL,
  num_grupos              SMALLINT,
  es_con_dieciseisavos    BOOLEAN     NOT NULL DEFAULT FALSE,
  num_partidos            SMALLINT    NOT NULL,
  num_estadios            SMALLINT,
  fecha_inicio            DATE        NOT NULL,
  fecha_fin               DATE,
  des_campeon             VARCHAR(60),
  des_decada              VARCHAR(6)  NOT NULL
);

CREATE TABLE dw.d_fase (
  id_fase         SMALLINT    PRIMARY KEY,
  id_fase_nk      VARCHAR(10) NOT NULL UNIQUE,
  des_fase        VARCHAR(40) NOT NULL,
  des_fase_en     VARCHAR(30),
  num_orden       SMALLINT    NOT NULL,
  id_tipo_fase    SMALLINT    NOT NULL,
  des_tipo_fase   VARCHAR(30) NOT NULL,
  es_eliminatoria BOOLEAN     NOT NULL
);

CREATE TABLE dw.d_seleccion (
  id_seleccion          SERIAL      PRIMARY KEY,
  id_seleccion_nk       VARCHAR(10) NOT NULL,
  id_fuente_nk          VARCHAR(10),
  cod_iso3              CHAR(3),
  cod_fifa              CHAR(3),
  des_seleccion_epoca   VARCHAR(60) NOT NULL,
  des_seleccion         VARCHAR(60) NOT NULL,
  des_seleccion_es      VARCHAR(60),
  des_seleccion_fifa    VARCHAR(60),
  des_federacion        VARCHAR(120),
  cod_confederacion     VARCHAR(8)  NOT NULL,
  des_confederacion     VARCHAR(40) NOT NULL,
  des_region            VARCHAR(40),
  des_nombre_anterior   VARCHAR(60),
  fecha_inicio_validez  DATE        NOT NULL,
  fecha_fin_validez     DATE        NOT NULL DEFAULT '9999-12-31',
  es_version_actual     BOOLEAN     NOT NULL DEFAULT TRUE,
  num_version           SMALLINT    NOT NULL DEFAULT 1,
  UNIQUE (id_seleccion_nk, num_version)
);

CREATE TABLE dw.d_estadio (
  id_estadio            SERIAL      PRIMARY KEY,
  id_estadio_nk         VARCHAR(10) NOT NULL UNIQUE,
  des_estadio           VARCHAR(80) NOT NULL,
  des_estadio_fifa      VARCHAR(80),
  des_ciudad            VARCHAR(60) NOT NULL,
  des_pais              VARCHAR(60) NOT NULL,
  cod_pais_iso3         CHAR(3),
  num_capacidad         INTEGER,
  num_capacidad_fjelstul INTEGER,
  num_altitud_m         SMALLINT,
  num_latitud           NUMERIC(8,5),
  num_longitud          NUMERIC(8,5),
  des_huso_horario      VARCHAR(10)
);

CREATE TABLE dw.d_jugador (
  id_jugador       SERIAL      PRIMARY KEY,
  id_jugador_nk    VARCHAR(60) NOT NULL UNIQUE,
  des_jugador      VARCHAR(80) NOT NULL,
  des_nombre       VARCHAR(60),
  des_apellidos    VARCHAR(60),
  des_jugador_norm VARCHAR(80) NOT NULL,
  fecha_nacimiento DATE,
  des_posicion     VARCHAR(20) NOT NULL DEFAULT 'Desconocida',
  cod_fuente       VARCHAR(20) NOT NULL
);

CREATE TABLE dw.d_arbitro (
  id_arbitro        SERIAL      PRIMARY KEY,
  id_arbitro_nk     VARCHAR(60) NOT NULL UNIQUE,
  des_arbitro       VARCHAR(80) NOT NULL,
  des_pais          VARCHAR(60),
  cod_confederacion VARCHAR(8),
  des_genero        VARCHAR(12) NOT NULL DEFAULT 'Desconocido'
);

CREATE TABLE dw.d_tipo_gol (
  id_tipo_gol   SMALLINT PRIMARY KEY,
  des_tipo_gol  VARCHAR(20) NOT NULL
);

CREATE TABLE dw.d_tipo_tarjeta (
  id_tipo_tarjeta      SMALLINT PRIMARY KEY,
  id_tipo_tarjeta_nk   VARCHAR(20) NOT NULL UNIQUE,
  des_tipo_tarjeta     VARCHAR(40) NOT NULL,
  num_peso_disciplinario SMALLINT NOT NULL,
  es_expulsion         BOOLEAN NOT NULL
);

CREATE TABLE dw.d_resultado (
  id_resultado     SMALLSERIAL PRIMARY KEY,
  des_resultado    VARCHAR(10) NOT NULL CHECK (des_resultado IN ('Victoria','Empate','Derrota')),
  des_decidido_en  VARCHAR(20) NOT NULL CHECK (des_decidido_en IN ('Tiempo reglamentario','Prórroga','Penaltis')),
  es_porteria_cero BOOLEAN     NOT NULL,
  es_goleada       BOOLEAN     NOT NULL,
  des_rol          VARCHAR(10) NOT NULL CHECK (des_rol IN ('Local','Visitante')),
  es_anfitrion     BOOLEAN     NOT NULL,
  UNIQUE (des_resultado, des_decidido_en, es_porteria_cero, es_goleada, des_rol, es_anfitrion)
);

CREATE TABLE dw.d_contexto_partido (
  id_contexto            SMALLSERIAL PRIMARY KEY,
  des_decidido_en        VARCHAR(20) NOT NULL CHECK (des_decidido_en IN ('Tiempo reglamentario','Prórroga','Penaltis')),
  es_juega_anfitrion     BOOLEAN NOT NULL,
  es_hay_seleccion_top   BOOLEAN NOT NULL,
  es_misma_confederacion BOOLEAN NOT NULL,
  es_goleada             BOOLEAN NOT NULL,
  es_hubo_expulsion      BOOLEAN NOT NULL,
  UNIQUE (des_decidido_en, es_juega_anfitrion, es_hay_seleccion_top, es_misma_confederacion, es_goleada, es_hubo_expulsion)
);

-- ============================================================================
--  4. DW - TABLAS DE HECHOS
-- ============================================================================

CREATE TABLE dw.f_equipo_partido (
  id_fecha                  INTEGER  NOT NULL REFERENCES dw.d_fecha,
  id_hora                   SMALLINT NOT NULL REFERENCES dw.d_hora,
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_fase                   SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_estadio                INTEGER  NOT NULL REFERENCES dw.d_estadio,
  id_seleccion              INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_rival        INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_arbitro                INTEGER  NOT NULL REFERENCES dw.d_arbitro,
  id_resultado              SMALLINT NOT NULL REFERENCES dw.d_resultado,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  id_partido_nk             VARCHAR(12) NOT NULL,
  num_partido               SMALLINT,
  des_grupo                 VARCHAR(12),
  num_jornada               SMALLINT,
  num_dia_torneo            SMALLINT,
  des_fuente_stats          VARCHAR(12) NOT NULL DEFAULT 'SIN_DATOS' CHECK (des_fuente_stats IN ('SIN_DATOS','STATSBOMB','FIFA_TC')),
  num_partidos              SMALLINT NOT NULL DEFAULT 1,
  num_goles_favor           SMALLINT NOT NULL CHECK (num_goles_favor  >= 0),
  num_goles_contra          SMALLINT NOT NULL CHECK (num_goles_contra >= 0),
  num_dif_gol               SMALLINT NOT NULL,
  num_victorias             SMALLINT NOT NULL,
  num_empates               SMALLINT NOT NULL,
  num_derrotas              SMALLINT NOT NULL,
  num_puntos_grupo          SMALLINT,
  num_porterias_cero        SMALLINT NOT NULL,
  num_prorroga              SMALLINT NOT NULL,
  num_tanda_penaltis        SMALLINT NOT NULL,
  num_penaltis_tanda_favor  SMALLINT,
  num_penaltis_tanda_contra SMALLINT,
  num_minutos_jugados       SMALLINT NOT NULL,
  num_amarillas             SMALLINT NOT NULL DEFAULT 0,
  num_rojas_directas        SMALLINT NOT NULL DEFAULT 0,
  num_dobles_amarillas      SMALLINT NOT NULL DEFAULT 0,
  num_expulsiones           SMALLINT NOT NULL DEFAULT 0,
  num_puntos_disciplina     SMALLINT NOT NULL DEFAULT 0,
  num_remates               SMALLINT,
  num_remates_puerta        SMALLINT,
  pct_posesion              NUMERIC(5,2),
  num_faltas                SMALLINT,
  num_xg                    NUMERIC(5,2),
  num_ranking_fifa          SMALLINT,
  num_ranking_fifa_rival    SMALLINT,
  num_dif_ranking           SMALLINT,
  num_victorias_sorpresa    SMALLINT NOT NULL DEFAULT 0,
  PRIMARY KEY (id_partido_nk, id_seleccion),
  CHECK (num_victorias + num_empates + num_derrotas = 1)
);

CREATE TABLE dw.f_partido (
  id_partido_nk             VARCHAR(12) PRIMARY KEY,
  id_fecha                  INTEGER  NOT NULL REFERENCES dw.d_fecha,
  id_hora                   SMALLINT NOT NULL REFERENCES dw.d_hora,
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_fase                   SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_estadio                INTEGER  NOT NULL REFERENCES dw.d_estadio,
  id_seleccion_local        INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_visitante    INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_arbitro                INTEGER  NOT NULL REFERENCES dw.d_arbitro,
  id_contexto               SMALLINT NOT NULL REFERENCES dw.d_contexto_partido,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  num_partido               SMALLINT,
  des_grupo                 VARCHAR(12),
  num_jornada               SMALLINT,
  num_dia_torneo            SMALLINT,
  num_partidos              SMALLINT NOT NULL DEFAULT 1,
  num_asistencia            INTEGER CHECK (num_asistencia IS NULL OR num_asistencia > 0),
  num_capacidad             INTEGER,
  pct_ocupacion             NUMERIC(6,2),
  num_goles_local           SMALLINT NOT NULL,
  num_goles_visitante       SMALLINT NOT NULL,
  num_goles_total           SMALLINT NOT NULL,
  num_dif_gol_abs           SMALLINT NOT NULL,
  num_prorroga              SMALLINT NOT NULL,
  num_tanda_penaltis        SMALLINT NOT NULL,
  num_duracion_nominal      SMALLINT NOT NULL,
  num_amarillas             SMALLINT NOT NULL DEFAULT 0,
  num_rojas                 SMALLINT NOT NULL DEFAULT 0,
  num_ranking_local         SMALLINT,
  num_ranking_visitante     SMALLINT,
  num_dif_ranking_abs       SMALLINT,
  num_partidos_desiguales   SMALLINT NOT NULL DEFAULT 0,
  num_sorpresas             SMALLINT NOT NULL DEFAULT 0
);

CREATE TABLE dw.f_gol (
  id_gol_nk                 VARCHAR(24) PRIMARY KEY,
  id_fecha                  INTEGER  NOT NULL REFERENCES dw.d_fecha,
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_fase                   SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_estadio                INTEGER  NOT NULL REFERENCES dw.d_estadio,
  id_seleccion              INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_rival        INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_jugador      INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_jugador                INTEGER  NOT NULL REFERENCES dw.d_jugador,
  id_minuto                 SMALLINT NOT NULL REFERENCES dw.d_minuto,
  id_tipo_gol               SMALLINT NOT NULL REFERENCES dw.d_tipo_gol,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  id_partido_nk             VARCHAR(12) NOT NULL,
  num_orden_gol_partido     SMALLINT NOT NULL,
  num_minuto_absoluto       SMALLINT NOT NULL,
  num_goles                 SMALLINT NOT NULL DEFAULT 1,
  num_goles_penalti         SMALLINT NOT NULL DEFAULT 0,
  num_autogoles             SMALLINT NOT NULL DEFAULT 0,
  num_es_primer_gol         SMALLINT NOT NULL DEFAULT 0,
  num_dif_marcador_tras_gol SMALLINT NOT NULL,
  UNIQUE (id_partido_nk, num_orden_gol_partido)
);

CREATE TABLE dw.f_tarjeta (
  id_tarjeta_nk             VARCHAR(24) PRIMARY KEY,
  id_fecha                  INTEGER  NOT NULL REFERENCES dw.d_fecha,
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_fase                   SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_estadio                INTEGER  NOT NULL REFERENCES dw.d_estadio,
  id_seleccion              INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_rival        INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_jugador                INTEGER  NOT NULL REFERENCES dw.d_jugador,
  id_minuto                 SMALLINT NOT NULL REFERENCES dw.d_minuto,
  id_tipo_tarjeta           SMALLINT NOT NULL REFERENCES dw.d_tipo_tarjeta,
  id_arbitro                INTEGER  NOT NULL REFERENCES dw.d_arbitro,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  id_partido_nk             VARCHAR(12) NOT NULL,
  num_minuto_absoluto       SMALLINT,
  num_tarjetas              SMALLINT NOT NULL DEFAULT 1,
  num_amarillas             SMALLINT NOT NULL,
  num_rojas_directas        SMALLINT NOT NULL,
  num_expulsiones           SMALLINT NOT NULL,
  num_puntos_disciplina     SMALLINT NOT NULL
);

CREATE TABLE dw.f_participacion (
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_seleccion              INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_fase_alcanzada         SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  des_grupo                 VARCHAR(12),
  num_ranking_fifa_previo   SMALLINT,
  num_puntos_fifa_previos   NUMERIC(8,2),
  num_partidos              SMALLINT NOT NULL,
  num_victorias             SMALLINT NOT NULL,
  num_empates               SMALLINT NOT NULL,
  num_derrotas              SMALLINT NOT NULL,
  num_goles_favor           SMALLINT NOT NULL,
  num_goles_contra          SMALLINT NOT NULL,
  num_puntos_grupo          SMALLINT,
  num_posicion_grupo        SMALLINT,
  num_pasa_fase_grupos      SMALLINT,
  num_mejor_tercero         SMALLINT NOT NULL DEFAULT 0,
  num_eliminada_primera_ko  SMALLINT NOT NULL DEFAULT 0,
  num_es_anfitrion          SMALLINT NOT NULL DEFAULT 0,
  num_es_debutante          SMALLINT NOT NULL DEFAULT 0,
  num_mundiales_previos     SMALLINT NOT NULL DEFAULT 0,
  num_edad_media_plantilla  NUMERIC(4,1),
  num_jugadores_plantilla   SMALLINT,
  num_posicion_final        SMALLINT,
  PRIMARY KEY (id_torneo, id_seleccion)
);

CREATE TABLE dw.f_penalti_tanda (
  id_penalti_nk             VARCHAR(24) PRIMARY KEY,
  id_fecha                  INTEGER  NOT NULL REFERENCES dw.d_fecha,
  id_torneo                 INTEGER  NOT NULL REFERENCES dw.d_torneo,
  id_fase                   SMALLINT NOT NULL REFERENCES dw.d_fase,
  id_seleccion              INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_seleccion_rival        INTEGER  NOT NULL REFERENCES dw.d_seleccion,
  id_jugador                INTEGER  NOT NULL REFERENCES dw.d_jugador,
  id_lote                   INTEGER  NOT NULL REFERENCES meta.etl_lote,
  id_partido_nk             VARCHAR(12) NOT NULL,
  num_orden_lanzamiento     SMALLINT NOT NULL,
  num_lanzamientos          SMALLINT NOT NULL DEFAULT 1,
  num_convertidos           SMALLINT NOT NULL,
  num_fallados              SMALLINT NOT NULL
);

-- ============================================================================
--  5. ÍNDICES
-- ============================================================================
CREATE INDEX ix_fep_torneo_fase ON dw.f_equipo_partido (id_torneo, id_fase);
CREATE INDEX ix_fep_seleccion   ON dw.f_equipo_partido (id_seleccion);
CREATE INDEX ix_fep_rival       ON dw.f_equipo_partido (id_seleccion_rival);
CREATE INDEX ix_fep_estadio     ON dw.f_equipo_partido (id_estadio);
CREATE INDEX ix_fep_fecha       ON dw.f_equipo_partido (id_fecha);
CREATE INDEX ix_fp_torneo_fase  ON dw.f_partido (id_torneo, id_fase);
CREATE INDEX ix_fp_estadio      ON dw.f_partido (id_estadio);
CREATE INDEX ix_fg_torneo       ON dw.f_gol (id_torneo, id_fase);
CREATE INDEX ix_fg_minuto       ON dw.f_gol (id_minuto);
CREATE INDEX ix_fg_jugador      ON dw.f_gol (id_jugador);
CREATE INDEX ix_fg_seleccion    ON dw.f_gol (id_seleccion);
CREATE INDEX ix_ft_torneo       ON dw.f_tarjeta (id_torneo, id_fase);
CREATE INDEX ix_ft_minuto       ON dw.f_tarjeta (id_minuto);
CREATE INDEX ix_ft_jugador      ON dw.f_tarjeta (id_jugador);
CREATE INDEX ix_fpa_seleccion   ON dw.f_participacion (id_seleccion);
CREATE INDEX ix_fpt_partido     ON dw.f_penalti_tanda (id_partido_nk);

-- ============================================================================
--  6. VISTA DE MINERÍA
-- ============================================================================
CREATE VIEW dw.v_mineria_partido AS
SELECT p.id_partido_nk,
       t.anyo,
       t.num_selecciones,
       fa.des_fase,
       fa.es_eliminatoria,
       sl.id_seleccion_nk                              AS equipo_local,
       sv.id_seleccion_nk                              AS equipo_visitante,
       sl.cod_confederacion                            AS confed_local,
       sv.cod_confederacion                            AS confed_visitante,
       (sl.cod_confederacion = sv.cod_confederacion)   AS misma_confederacion,
       p.num_ranking_local                             AS ranking_local,
       p.num_ranking_visitante                         AS ranking_visitante,
       (p.num_ranking_visitante - p.num_ranking_local) AS dif_ranking,
       COALESCE(pl.num_mundiales_previos, 0)           AS mundiales_previos_local,
       COALESCE(pv.num_mundiales_previos, 0)           AS mundiales_previos_visitante,
       COALESCE(pl.num_es_anfitrion, 0)                AS local_es_anfitrion,
       COALESCE(pv.num_es_anfitrion, 0)                AS visitante_es_anfitrion,
       h.des_franja,
       CASE WHEN p.num_goles_local > p.num_goles_visitante THEN 'LOCAL'
            WHEN p.num_goles_local < p.num_goles_visitante THEN 'VISITANTE'
            ELSE 'EMPATE' END                          AS clase_resultado,
       p.num_goles_total                               AS goles_totales,
       CASE WHEN t.anyo < 2026 THEN 'ENTRENAMIENTO' ELSE 'EVALUACION' END AS conjunto
  FROM dw.f_partido p
  JOIN dw.d_torneo    t  ON t.id_torneo     = p.id_torneo
  JOIN dw.d_fase      fa ON fa.id_fase      = p.id_fase
  JOIN dw.d_seleccion sl ON sl.id_seleccion = p.id_seleccion_local
  JOIN dw.d_seleccion sv ON sv.id_seleccion = p.id_seleccion_visitante
  JOIN dw.d_hora      h  ON h.id_hora       = p.id_hora
  LEFT JOIN dw.f_participacion pl ON pl.id_torneo = p.id_torneo AND pl.id_seleccion = p.id_seleccion_local
  LEFT JOIN dw.f_participacion pv ON pv.id_torneo = p.id_torneo AND pv.id_seleccion = p.id_seleccion_visitante
 WHERE p.num_ranking_local IS NOT NULL AND p.num_ranking_visitante IS NOT NULL;

-- ============================================================================
--  7. DATOS INICIALES
-- ============================================================================

INSERT INTO meta.etl_fuente (cod_fuente, des_fuente, des_formato, url_origen, des_licencia) VALUES
 ('FJELSTUL',     'Fjelstul World Cup Database v1.2.0 (1930-2022; al DW pasa 2010-2022)', 'CSV',  'https://github.com/jfjelstul/worldcup',          'CC-BY-SA 4.0'),
 ('OPENFOOTBALL', 'openfootball/worldcup.json (2010-2026, full)',            'JSON', 'https://github.com/openfootball/worldcup.json',  'Dominio público'),
 ('FIFA_TC26',    'FIFA Training Centre 2026 via Alamyy/Worldcup26',         'CSV',  'https://github.com/Alamyy/Worldcup26',           'CC BY 4.0 (revisar términos FIFA)'),
 ('STATSBOMB',    'StatsBomb Open Data (Mundiales 2018 y 2022)',             'JSON', 'https://github.com/statsbomb/open-data',         'Uso no comercial con atribución'),
 ('RANKING_FIFA', 'Ranking FIFA masculino 1992-2026',                        'CSV',  'https://inside.fifa.com/fifa-world-ranking/men', 'Revisar licencia del CSV usado'),
 ('REF_MANUAL',   'Ficheros de referencia mantenidos por el equipo',         'XLSX', NULL,                                             'Propia');

INSERT INTO meta.cfg_parametro (cod_parametro, des_valor, des_parametro) VALUES
 ('UMBRAL_SORPRESA_PUESTOS', '20',   'Diferencia mínima de puestos FIFA para considerar desigual un partido'),
 ('TOP_RANKING',             '15',   'Puestos del ranking FIFA que definen una selección top'),
 ('MARGEN_GOLEADA',          '3',    'Diferencia de goles a partir de la cual el resultado es una goleada'),
 ('PUNTOS_VICTORIA',         '3',    'Puntos por victoria: todo el histórico se recalcula con 3-1-0 para poder comparar'),
 ('ANYO_INICIO_CARGA',       '2010', 'Primer año que pasa de staging al DW; el staging conserva todo Fjelstul para calcular debutantes y mundiales previos'),
 ('TOLERANCIA_OCUPACION',    '1.05', 'Máximo asistencia/capacidad admitido antes de marcar aviso');

INSERT INTO meta.dq_regla (cod_regla, des_regla, des_capa, des_severidad) VALUES
 ('OR01','La cabecera de cada fichero coincide con el esquema esperado (columnas obligatorias presentes)','ORIGEN','BLOQUEANTE'),
 ('OR02','El número de filas de cada CSV de Fjelstul coincide con el publicado en el codebook de la versión cargada','ORIGEN','BLOQUEANTE'),
 ('OR03','Hash SHA-256 y tamaño de cada recurso registrados en meta.etl_descarga; si cambian se marca es_hay_cambios','ORIGEN','AVISO'),
 ('OR04','openfootball 2026: 104 partidos, 48 selecciones distintas y marcador coherente (ft, et, p)','ORIGEN','BLOQUEANTE'),
 ('ST01','Sin duplicados en las claves naturales de staging (match_id, goal_id, booking_id, ...)','STAGING','BLOQUEANTE'),
 ('ST02','Fechas válidas y dentro del rango de fechas del torneo','STAGING','BLOQUEANTE'),
 ('ST03','Minuto con formato válido (NN o NN+N) y no superior a 120+20','STAGING','BLOQUEANTE'),
 ('ST04','El 100% de las selecciones de origen esta resuelto en meta.xref_seleccion','STAGING','BLOQUEANTE'),
 ('ST05','El 100% de los estadios de origen esta resuelto en meta.xref_estadio','STAGING','BLOQUEANTE'),
 ('ST06','Jugadores: emparejamiento registrado con su método; los difusos quedan pendientes de revision','STAGING','AVISO'),
 ('ST07','Filtro de género y de año: solo torneos masculinos desde ANYO_INICIO_CARGA (Fjelstul mezcla masculino y femenino, 1930-2022)','STAGING','BLOQUEANTE'),
 ('ST08','Asistencia mayor que 0 y no superior a 200000','STAGING','AVISO'),
 ('DW01','Integridad referencial: ninguna clave foránea huérfana en las tablas de hechos','DW','BLOQUEANTE'),
 ('DW02','Unicidad del grano en cada tabla de hechos','DW','BLOQUEANTE'),
 ('DW03','Número de partidos por torneo igual al esperado (64 con 32 selecciones, 104 en 2026, ...)','DW','BLOQUEANTE'),
 ('DW04','f_equipo_partido contiene exactamente 2 filas por partido','DW','BLOQUEANTE'),
 ('DW05','La suma de goles a favor de los dos equipos es igual al número de filas de f_gol del partido','DW','BLOQUEANTE'),
 ('DW06','Filas de f_tarjeta = suma de amarillas y rojas directas de f_equipo_partido','DW','BLOQUEANTE'),
 ('DW07','Ocupación entre 0 y TOLERANCIA_OCUPACION; por encima de 100% se marca para revision','DW','AVISO'),
 ('DW08','Cada selección participante tiene ranking FIFA previo al torneo','DW','AVISO'),
 ('DW09','Mejores terceros clasificados: 8 en 2026 y ninguno en 2010-2022','DW','BLOQUEANTE'),
 ('DW10','SCD2 de d_seleccion: una sola versión vigente por clave natural y sin solapes de fechas','DW','BLOQUEANTE'),
 ('DW11','d_fecha sin huecos entre 2010-01-01 y 2026-12-31','DW','AVISO'),
 ('CR01','2026: goles totales de openfootball igual a los de FIFA Training Centre (verificado: 308 y 308)','CRUZADA','BLOQUEANTE'),
 ('CR02','2026: rojas directas de openfootball igual a FIFA TC (verificado: 13 y 13); amarillas con tolerancia de 1','CRUZADA','AVISO'),
 ('CR03','Asistencia total por torneo igual a la cifra oficial (2018: 3031768; 2022: 3404252, verificado)','CRUZADA','AVISO'),
 ('CR04','Fjelstul: filas de goals por partido igual a la suma del marcador (verificado: 0 diferencias en los 384 partidos de 2002-2022, que incluyen los 256 de 2010-2022)','CRUZADA','BLOQUEANTE');

INSERT INTO dw.d_fase (id_fase, id_fase_nk, des_fase, des_fase_en, num_orden, id_tipo_fase, des_tipo_fase, es_eliminatoria) VALUES
 (1,'GRP', 'Fase de grupos',         'group stage',       1, 1, 'Fase de grupos', FALSE),
 (2,'R32', 'Dieciseisavos de final', 'round of 32',       2, 2, 'Eliminatoria',   TRUE),
 (3,'R16', 'Octavos de final',       'round of 16',       3, 2, 'Eliminatoria',   TRUE),
 (4,'QF',  'Cuartos de final',       'quarter-finals',    4, 2, 'Eliminatoria',   TRUE),
 (5,'SF',  'Semifinales',            'semi-finals',       5, 2, 'Eliminatoria',   TRUE),
 (6,'3P',  'Tercer puesto',          'third-place match', 6, 2, 'Eliminatoria',   TRUE),
 (7,'F',   'Final',                  'final',             7, 2, 'Eliminatoria',   TRUE);

INSERT INTO dw.d_tipo_gol (id_tipo_gol, des_tipo_gol) VALUES (1,'Jugada'), (2,'Penalti'), (3,'Autogol');

INSERT INTO dw.d_tipo_tarjeta (id_tipo_tarjeta, id_tipo_tarjeta_nk, des_tipo_tarjeta, num_peso_disciplinario, es_expulsion) VALUES
 (1,'AMARILLA',       'Amarilla',                      1, FALSE),
 (2,'DOBLE_AMARILLA', 'Segunda amarilla (expulsión)',  2, TRUE),
 (3,'ROJA_DIRECTA',   'Roja directa',                  3, TRUE);

INSERT INTO dw.d_arbitro  (id_arbitro, id_arbitro_nk, des_arbitro)                          VALUES (-1,'DESCONOCIDO','Desconocido');
INSERT INTO dw.d_jugador  (id_jugador, id_jugador_nk, des_jugador, des_jugador_norm, cod_fuente) VALUES (-1,'DESCONOCIDO','Desconocido','DESCONOCIDO','SISTEMA');
INSERT INTO dw.d_hora     (id_hora, hora_hhmm, num_hora, num_minuto, id_franja, des_franja) VALUES (-1,'--:--',-1,-1,0,'Sin hora');
INSERT INTO dw.d_minuto   (id_minuto, num_minuto_reglamentario, num_minuto_anyadido, des_etiqueta, id_periodo, des_periodo,
                           es_tiempo_anyadido, es_prorroga, id_tramo15, des_tramo15, id_tramo30, des_tramo30)
                   VALUES (-1,0,0,'n/d',0,'Desconocido',FALSE,FALSE,0,'Desconocido',0,'Desconocido');

INSERT INTO dw.d_fecha (id_fecha, fecha, id_anyo, id_trimestre, des_trimestre, id_mes, num_mes, des_mes,
                        num_dia_mes, num_dia_semana, des_dia_semana, es_fin_semana, num_semana_iso)
SELECT to_char(d,'YYYYMMDD')::int,
       d::date,
       extract(year from d)::int,
       extract(year from d)::int*10 + extract(quarter from d)::int,
       'T' || extract(quarter from d)::int,
       extract(year from d)::int*100 + extract(month from d)::int,
       extract(month from d)::int,
       (ARRAY['Enero','Febrero','Marzo','Abril','Mayo','Junio','Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre'])[extract(month from d)::int],
       extract(day from d)::int,
       extract(isodow from d)::int,
       (ARRAY['Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'])[extract(isodow from d)::int],
       extract(isodow from d) IN (6,7),
       extract(week from d)::int
  FROM generate_series('2010-01-01'::date, '2026-12-31'::date, interval '1 day') AS g(d);

INSERT INTO dw.d_hora (id_hora, hora_hhmm, num_hora, num_minuto, id_franja, des_franja)
SELECT (m/60)*100 + (m%60),
       lpad((m/60)::text,2,'0') || ':' || lpad((m%60)::text,2,'0'),
       m/60, m%60,
       CASE WHEN m/60 < 6 THEN 1 WHEN m/60 < 12 THEN 2 WHEN m/60 < 18 THEN 3 ELSE 4 END,
       CASE WHEN m/60 < 6 THEN 'Madrugada' WHEN m/60 < 12 THEN 'Mañana' WHEN m/60 < 18 THEN 'Tarde' ELSE 'Noche' END
  FROM generate_series(0,1439) AS g(m);

INSERT INTO dw.d_minuto (id_minuto, num_minuto_reglamentario, num_minuto_anyadido, des_etiqueta, id_periodo, des_periodo,
                         es_tiempo_anyadido, es_prorroga, id_tramo15, des_tramo15, id_tramo30, des_tramo30)
WITH base AS (
  SELECT g AS mr, 0 AS ma FROM generate_series(1,120) g
  UNION ALL SELECT 45,  g FROM generate_series(1,20) g
  UNION ALL SELECT 90,  g FROM generate_series(1,20) g
  UNION ALL SELECT 105, g FROM generate_series(1,10) g
  UNION ALL SELECT 120, g FROM generate_series(1,10) g
), calc AS (
  SELECT mr, ma,
         CASE WHEN mr <= 45 THEN 1 WHEN mr <= 90 THEN 2 WHEN mr <= 105 THEN 3 ELSE 4 END AS per,
         CASE WHEN ma > 0 AND mr = 45 THEN 4
              WHEN ma > 0 AND mr = 90 THEN 8
              WHEN mr <= 15 THEN 1 WHEN mr <= 30 THEN 2 WHEN mr <= 45 THEN 3
              WHEN mr <= 60 THEN 5 WHEN mr <= 75 THEN 6 WHEN mr <= 90 THEN 7
              WHEN mr <= 105 THEN 9 ELSE 10 END AS t15,
         CASE WHEN ma > 0 OR mr > 90 THEN 4 WHEN mr <= 30 THEN 1 WHEN mr <= 60 THEN 2 ELSE 3 END AS t30
    FROM base
)
SELECT mr*100 + ma, mr, ma,
       mr::text || CASE WHEN ma > 0 THEN '+' || ma ELSE '' END || '''',
       per,
       (ARRAY['1ª parte','2ª parte','Prórroga 1ª parte','Prórroga 2ª parte'])[per],
       (ma > 0),
       (mr > 90),
       t15,
       (ARRAY['1-15''','16-30''','31-45''','45+ (añadido 1ª parte)','46-60''','61-75''','76-90''','90+ (añadido 2ª parte)','Prórroga 1ª parte','Prórroga 2ª parte'])[t15],
       t30,
       (ARRAY['0-30''','31-60''','61-90''','Añadido / Prórroga'])[t30]
  FROM calc;
