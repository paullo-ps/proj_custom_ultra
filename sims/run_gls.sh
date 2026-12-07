#!/usr/bin/env bash
# ==============================================================================
# sims/run_gls.sh
# Executa simulacao Gate-Level (GLS + SDF) do `nco_ring_custom` (RUN_2026-12-03_14-01-46)
# nos 3 corners nominais (TT, SS, FF) usando Icarus Verilog (-gspecify -ginterconnect -T max).
# Gera logs e ondas VCD em sims/out/ e opcionalmente abre o GTKWave com `--gui`.
# ==============================================================================
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

PDK_ROOT="${PDK_ROOT:-/home/paulo/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71}"
HD_VERILOG="$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/verilog"
RUN_FINAL="../runs/RUN_2026-12-03_14-01-46/final"
NL_FILE="$RUN_FINAL/nl/nco_ring_custom.nl.v"
SDF_BASE="$RUN_FINAL/sdf"

mkdir -p out

OPEN_GUI=0
USE_PEX=0
for arg in "$@"; do
    case "$arg" in
        --gui) OPEN_GUI=1 ;;
        --pex) USE_PEX=1 ;;
    esac
done

run_corner() {
    local corner="$1"
    local ro_period_ns="$2"
    local sdf_file="$SDF_BASE/$corner/nco_ring_custom__${corner}.sdf"
    local vvp_out="out/sim_gls_${corner}.vvp"
    local vcd_out="out/nco_ring_custom_gls_${corner}.vcd"
    local log_out="out/gls_${corner}.log"

    echo "=== Compilando e simulando GLS+SDF [$corner | RO_PERIOD_NS=${ro_period_ns} ns] ==="
    if [[ ! -f out/sky130_fd_sc_hd_gls.v ]]; then
        sed 's/^(SHORT => VPWR)/\/\/ (SHORT => VPWR)/g' "$HD_VERILOG/sky130_fd_sc_hd.v" > out/sky130_fd_sc_hd_gls.v
    fi
    iverilog -g2012 -gspecify -ginterconnect -T max \
        -D"SDF_FILE=\"$sdf_file\"" \
        -D"VCD_FILE=\"$vcd_out\"" \
        -D"RO_PERIOD_NS=$ro_period_ns" \
        -o "$vvp_out" \
        "$HD_VERILOG/primitives.v" \
        out/sky130_fd_sc_hd_gls.v \
        ro_custom_macro_behav.v \
        "$NL_FILE" \
        tb_nco_ring_custom_gls.v

    vvp "$vvp_out" | tee "$log_out"
}

if [[ "$USE_PEX" -eq 1 ]]; then
    # Periodos medidos na extracao PEX R+C completa (Magic + ngspice)
    run_corner "nom_tt_025C_1v80" "${RO_PERIOD_TT:-11.241}"
    run_corner "nom_ss_100C_1v60" "${RO_PERIOD_SS:-19.800}"
    run_corner "nom_ff_n40C_1v95" "${RO_PERIOD_FF:-7.420}"
else
    # Periodo nominal de 100 MHz (10.0 ns) nos 3 corners SDF
    run_corner "nom_tt_025C_1v80" "${RO_PERIOD_TT:-10.0}"
    run_corner "nom_ss_100C_1v60" "${RO_PERIOD_SS:-10.0}"
    run_corner "nom_ff_n40C_1v95" "${RO_PERIOD_FF:-10.0}"
fi

echo "=== Arquivos VCD gerados em sims/out/ ==="
ls -lh out/*.vcd out/*.log

if [[ "$OPEN_GUI" -eq 1 ]]; then
    echo "Abrindo GTKWave (corner TT)..."
    gtkwave "out/nco_ring_custom_gls_nom_tt_025C_1v80.vcd" nco_ring_custom.gtkw &
fi
