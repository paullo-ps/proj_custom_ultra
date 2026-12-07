#!/usr/bin/env bash
# ==============================================================================
# scripts/run_validation.sh
# Pipeline completo de validacao pos-layout + geracao de todas as figuras:
#   SECAO 1: PEX completo da macro (Magic + ngspice C-only, R+C, PVT, jitter e .dat)
#   SECAO 2: GLS + SDF do top-level nos 3 corners (TT, SS, FF -> logs e VCD)
#   SECAO 3: Geracao dos 5 graficos PNG em ../../docs/figs/ via plot_results.py
#
# Modos de uso (a partir de projects/proj_custom_ultra):
#   bash scripts/run_validation.sh            # roda PEX + GLS + graficos
#   bash scripts/run_validation.sh --extract  # forca re-extracao PEX no Magic + tudo
#   bash scripts/run_validation.sh --plots    # roda apenas o Python para recriar os PNGs
# ==============================================================================
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

PEX_FLAG=""
PLOTS_ONLY=0

for arg in "$@"; do
    case "$arg" in
        --extract)
            PEX_FLAG="--extract"
            ;;
        --plots)
            PLOTS_ONLY=1
            ;;
        -h|--help)
            sed -n '2,13p' "${BASH_SOURCE[0]}"
            exit 0
            ;;
        *)
            echo "Opcao invalida: $arg (use --extract, --plots ou --help)"
            exit 1
            ;;
    esac
done

if [[ "$PLOTS_ONLY" -eq 0 ]]; then
    # === SECAO 1: Validacao analogica PEX da macro (macros/pex/run_pex.sh) ===
    echo ">>> [1/3] Rodando PEX completo da macro..."
    bash macros/pex/run_pex.sh $PEX_FLAG

    # === SECAO 2: Validacao digital GLS+SDF do top-level (sims/run_gls.sh) ===
    echo ">>> [2/3] Rodando GLS + SDF nos 3 corners..."
    bash sims/run_gls.sh
fi

# === SECAO 3: Geracao consolidada das 5 figuras PNG (scripts/plot_results.py) ===
echo ">>> [3/3] Gerando figuras em ../../docs/figs/..."
python3 scripts/plot_results.py

echo "=== VALIDACAO POS-LAYOUT E FIGURAS CONCLUIDAS! ==="
