#!/usr/bin/env bash
# ==============================================================================
# scripts/run_top.sh
# Dispara o fluxo ASIC completo RTL-to-GDSII do chip `nco_ring_custom`
# no LibreLane (PDK sky130A), integrando a macro custom ao NCO em `sky130_fd_sc_hd`.
# ==============================================================================
set -euo pipefail

# Entra na raiz de proj_custom_ultra/ para resolver os caminhos `dir::` do config.json
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Executa o fluxo Classic completo (sintese -> floorplan -> PDN -> PnR -> sign-off)
nix-shell "$HOME/librelane" --run "librelane --pdk sky130A config.json"
