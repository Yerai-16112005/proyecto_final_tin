@echo off
setlocal enabledelayedexpansion

set "SCRIPT_DIR=%~dp0"
set "LOG_DIR=%SCRIPT_DIR%logs"
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"

if defined PENTAHO_HOME (
    set "PAN_BIN=%PENTAHO_HOME%\Pan.bat"
) else (
    for /d %%D in ("C:\data-integration*" "C:\Pentaho\data-integration*" "%USERPROFILE%\data-integration*" "%USERPROFILE%\Desktop\data-integration*" "%USERPROFILE%\Downloads\data-integration*") do (
        if exist "%%D\Pan.bat" set "PAN_BIN=%%D\Pan.bat"
    )
)

if not defined PAN_BIN (
    echo [ERROR] No se encontro Pan.bat. Define PENTAHO_HOME apuntando a data-integration.
    exit /b 1
)

echo === Iniciando carga completa ETL con %PAN_BIN% ===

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
        exit /b 1
    )
    echo     [OK] %%K finalizado
)

echo === Todas las transformaciones finalizaron correctamente ===
pause