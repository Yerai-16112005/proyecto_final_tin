@echo off
setlocal enabledelayedexpansion

set "SCRIPT_DIR=%~dp0"
set "DOCKER_DIR=%SCRIPT_DIR%..\dw-mundial"
set "LOG_DIR=%SCRIPT_DIR%logs"
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"

echo === 1. Levantando contenedor PostgreSQL con Docker Compose ===
docker compose -f "%DOCKER_DIR%\docker-compose.yml" up -d
if errorlevel 1 (
    echo [ERROR] No se pudo levantar Docker Compose. Asegurate de que Docker Desktop esta abierto.
    pause
    exit /b 1
)

echo === 2. Esperando a que PostgreSQL y el esquema meta esten listos ===
:wait_pg
docker exec dw_mundial_pg psql -h localhost -U bi_user -d mundial -c "SELECT 1 FROM meta.etl_lote LIMIT 1;" >nul 2>&1
if errorlevel 1 (
    timeout /t 2 /nobreak >nul
    goto wait_pg
)
echo     [OK] PostgreSQL y base de datos mundial operativos

echo === 3. Inicializando lote base en meta.etl_lote ===
docker exec dw_mundial_pg psql -h localhost -U bi_user -d mundial -c "INSERT INTO meta.etl_lote (id_lote, des_job, tipo_carga, des_observaciones) VALUES (1, 'CARGA_INICIAL_MANUAL', 'COMPLETA', 'Lote inicial de pruebas') ON CONFLICT (id_lote) DO NOTHING;"
if errorlevel 1 (
    echo [ERROR] Fallo al insertar el lote inicial en meta.etl_lote.
    pause
    exit /b 1
)
echo     [OK] Lote base asegurado

if defined PENTAHO_HOME (
    set "PAN_BIN=%PENTAHO_HOME%\Pan.bat"
) else (
    for /d %%D in ("C:\data-integration*" "C:\Pentaho\data-integration*" "%USERPROFILE%\data-integration*" "%USERPROFILE%\Desktop\data-integration*" "%USERPROFILE%\Downloads\data-integration*") do (
        if exist "%%D\Pan.bat" set "PAN_BIN=%%D\Pan.bat"
    )
)

if not defined PAN_BIN (
    echo [ERROR] No se encontro Pan.bat. Define PENTAHO_HOME apuntando a data-integration.
    pause
    exit /b 1
)

echo === 4. Iniciando carga completa ETL con %PAN_BIN% ===

for %%K in (
    t_stg_referencias.ktr
    t_stg_fjelstul.ktr
    t_stg_csv_extra.ktr
    t_stg_openfootball.ktr
    t_stg_statsbomb.ktr
    t_meta_xref_entidades.ktr
    t_meta_xref_personas.ktr
    t_dw_dimensiones.ktr
    t_dw_hechos_partido.ktr
    t_dw_hechos_eventos.ktr
) do (
    echo --^> Ejecutando %%K ...
    call "%PAN_BIN%" /file:"%SCRIPT_DIR%%%K" /level:Basic > "%LOG_DIR%\%%~nK.log" 2>&1
    if errorlevel 1 (
        echo [ERROR] Fallo en %%K. Revisa logs\%%~nK.log
        pause
        exit /b 1
    )
    echo     [OK] %%K finalizado
)

echo === Todas las transformaciones finalizaron correctamente ===
pause