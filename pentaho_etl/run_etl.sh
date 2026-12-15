#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCKER_DIR="$SCRIPT_DIR/../dw-mundial"
LOG_DIR="$SCRIPT_DIR/logs"
ENV_CACHE="$SCRIPT_DIR/.pentaho_env"
mkdir -p "$LOG_DIR"

echo "=== 1. Levantando contenedor PostgreSQL con Docker Compose ==="
if ! docker compose -f "$DOCKER_DIR/docker-compose.yml" up -d; then
  echo "[ERROR] No se pudo levantar Docker Compose. Asegurate de que Docker esta arrancado."
  exit 1
fi

echo "=== 2. Esperando a que PostgreSQL y el esquema meta esten listos ==="
until docker exec dw_mundial_pg psql -h localhost -U bi_user -d mundial \
      -c "SELECT 1 FROM meta.etl_lote LIMIT 1;" >/dev/null 2>&1; do
  sleep 2
done
echo "    [OK] PostgreSQL y base de datos mundial operativos"

echo "=== 3. Inicializando lote base en meta.etl_lote ==="
if ! docker exec dw_mundial_pg psql -h localhost -U bi_user -d mundial -c \
  "INSERT INTO meta.etl_lote (id_lote, des_job, tipo_carga, des_observaciones)
   VALUES (1, 'CARGA_INICIAL_MANUAL', 'COMPLETA', 'Lote inicial de pruebas')
   ON CONFLICT (id_lote) DO NOTHING;"; then
  echo "[ERROR] Fallo al insertar el lote inicial en meta.etl_lote."
  exit 1
fi
echo "    [OK] Lote base asegurado"

# Localizar pan.sh (con caché local)
if [[ -f "$ENV_CACHE" ]]; then
  source "$ENV_CACHE"
fi
if [[ -z "${PAN_BIN:-}" || ! -x "$PAN_BIN" ]]; then
  if [[ -n "${PENTAHO_HOME:-}" && -x "$PENTAHO_HOME/pan.sh" ]]; then
    PAN_BIN="$PENTAHO_HOME/pan.sh"
  else
    echo "Buscando pan.sh en el sistema (solo la primera vez)..."
    PAN_BIN="$(find "$HOME" /opt /usr/local /var -name "pan.sh" 2>/dev/null | head -n 1 || true)"
  fi
fi
if [[ -z "${PAN_BIN:-}" || ! -x "$PAN_BIN" ]]; then
  echo "[ERROR] No se encontro pan.sh. Define PENTAHO_HOME apuntando a data-integration:"
  echo "        PENTAHO_HOME=/ruta/a/data-integration ./run_etl.sh"
  exit 1
fi
echo "PAN_BIN=\"$PAN_BIN\"" > "$ENV_CACHE"

echo "=== 4. Iniciando carga completa ETL con $PAN_BIN ==="

TRANSFORMACIONES=(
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
)

for ktr in "${TRANSFORMACIONES[@]}"; do
  echo "--> Ejecutando $ktr ..."
  if ! "$PAN_BIN" -file="$SCRIPT_DIR/$ktr" -level=Basic > "$LOG_DIR/${ktr%.ktr}.log" 2>&1; then
    echo "[ERROR] Fallo en $ktr. Revisa logs/${ktr%.ktr}.log"
    exit 1
  fi
  echo "    [OK] $ktr finalizado"
done

echo "=== Todas las transformaciones finalizaron correctamente ==="
