#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$SCRIPT_DIR/logs"
ENV_CACHE="$SCRIPT_DIR/.pentaho_env"
mkdir -p "$LOG_DIR"

# 1. Cargar caché local si existe
if [[ -f "$ENV_CACHE" ]]; then
  source "$ENV_CACHE"
fi

# 2. Buscar pan.sh si no está definido o no es válido
if [[ -z "${PAN_BIN:-}" || ! -x "$PAN_BIN" ]]; then
  if [[ -n "${PENTAHO_HOME:-}" && -x "$PENTAHO_HOME/pan.sh" ]]; then
    PAN_BIN="$PENTAHO_HOME/pan.sh"
  else
    echo "Buscando pan.sh en el sistema (solo la primera vez)..."
    PAN_BIN="$(find "$HOME" /opt /usr/local /var -name "pan.sh" 2>/dev/null | head -n 1 || true)"
  fi
fi

if [[ -z "${PAN_BIN:-}" || ! -x "$PAN_BIN" ]]; then
  echo "[ERROR] No se encontró pan.sh en $HOME, /opt, /usr/local ni /var."
  echo "Indica la ruta manualmente una vez con: PENTAHO_HOME=/ruta/a/data-integration ./run_etl.sh"
  exit 1
fi

# Guardar en caché local para próximas ejecuciones
echo "PAN_BIN=\"$PAN_BIN\"" > "$ENV_CACHE"

TRANSFORMACIONES=(
  # Fase 1: Staging
  "t_stg_referencias.ktr"
  "t_stg_fjelstul.ktr"
  "t_stg_csv_extra.ktr"
  "t_stg_openfootball.ktr"
  "t_stg_statsbomb.ktr"
  # Fase 2: Tablas puente de resolución de entidades (Meta)
  "t_meta_xref_entidades.ktr"
  "t_meta_xref_personas.ktr"
  # Fase 3: Dimensiones Data Warehouse
  "t_dw_dimensiones.ktr"
  # Fase 4: Tablas de Hechos Data Warehouse
  "t_dw_hechos_partidos.ktr"
  "t_dw_hechos_partidos.ktr"
  "t_dw_hechos_eventos.ktr"
)

TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
echo "=== Iniciando pipeline ETL ($TIMESTAMP) usando $PAN_BIN ==="

STEP=0
for ktr in "${TRANSFORMACIONES[@]}"; do
  STEP=$((STEP + 1))
  KTR_PATH="$SCRIPT_DIR/$ktr"
  LOG_FILE="$LOG_DIR/${STEP}_${ktr%.ktr}_$TIMESTAMP.log"
  echo "--> [$STEP/${#TRANSFORMACIONES[@]}] Ejecutando $ktr ..."
  "$PAN_BIN" -file="$KTR_PATH" -level=Basic > "$LOG_FILE" 2>&1
  echo "    [OK] $ktr finalizado (log: logs/$(basename "$LOG_FILE"))"
done

echo "=== Todas las transformaciones finalizaron correctamente ==="
