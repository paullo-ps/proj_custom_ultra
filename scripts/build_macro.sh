#!/usr/bin/env bash
# ==============================================================================
# scripts/build_macro.sh
# Pipeline de construção e sign-off isolado da macro full-custom `ro_custom_macro`:
#   1) Gera layout hierárquico (.mag), GDSII, LEF abstrato (-hide) e netlist SPICE em macros/build/
#   2) Executa Netgen LVS comparando layout extraído contra macros/spice/ro_custom_macro_lvs.spice
#   3) Reabre o GDSII exportado no Magic em modo `drc(full)` para garantir 0 DRC pós-streamout
#   4) Publica ro_custom_macro.gds em macros/gds/ e ro_custom_macro.lef em macros/lef/
# ==============================================================================
set -euo pipefail

# Garante execução relativa à raiz de projects/proj_custom_ultra/
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Caminhos do PDK SkyWater 130 nm (sky130A) usados por Magic e Netgen
export PDK_ROOT="/home/paulo/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71"
export PDK="sky130A"
MAGICRC="$PDK_ROOT/$PDK/libs.tech/magic/sky130A.magicrc"
NETGEN_SETUP="$PDK_ROOT/$PDK/libs.tech/netgen/sky130A_setup.tcl"

# Garante estrutura limpa em macros/build/
mkdir -p macros/build macros/gds macros/lef
rm -f macros/build/*.mag macros/build/*.ext macros/build/st_buf_1v8.gds macros/build/st_buf_1v8.lef \
      macros/build/ro_custom_macro.gds macros/build/ro_custom_macro.lef \
      macros/build/ro_custom_macro_extracted.spice macros/build/lvs_report.txt

# Executa Magic e Netgen dentro de macros/build/ para isolar todos os intermediários
cd macros/build

# Etapa 1: gera célula unitária st_buf_1v8 (14,70 um2), subcélulas e ro_custom_macro (237,60 um2)
echo "=== 1. Rodando Magic ULTRA (st_buf_1v8 + ro_custom_macro + DRC + SPICE + GDS + LEF) ==="
nix-shell "$HOME/librelane" --run \
  "PDK_ROOT='$PDK_ROOT' PDK='$PDK' magic -dnull -noconsole -rcfile '$MAGICRC' < ../../scripts/build_ro_custom.tcl"

# Etapa 2: verifica equivalência elétrica (63 MOSFETs, 33 redes, 5 pinos)
echo "=== 2. Rodando Netgen LVS (macros/build/ro_custom_macro_extracted.spice vs macros/spice/ro_custom_macro_lvs.spice) ==="
nix-shell "$HOME/librelane" --run \
  "netgen -batch lvs 'ro_custom_macro_extracted.spice ro_custom_macro' '../spice/ro_custom_macro_lvs.spice ro_custom_macro' '$NETGEN_SETUP' lvs_report.txt"

# Etapa 3: checa o GDSII após streamout (idêntico ao Magic.DRC do LibreLane)
echo "=== 3. Validando GDS exportado em drc(full) ==="
nix-shell "$HOME/librelane" --run \
  "PDK_ROOT='$PDK_ROOT' PDK='$PDK' magic -dnull -noconsole -rcfile '$MAGICRC' << 'EOF'
gds read ro_custom_macro.gds
load ro_custom_macro
drc style drc(full)
drc check
drc catchup
box values -5um -5um 20um 22um
puts stdout \"=== GDS_FULL DRC COUNT ===\"
drc count
foreach item [drc listall why] { puts stdout \"GDS_FULL_DRC: \$item\" }
quit -noprompt
EOF"

# Publica os views finais da macro consumidos por config.json
cp ro_custom_macro.gds ../gds/
cp ro_custom_macro.lef ../lef/

# Exibe o sumário final do LVS diretamente no terminal
echo "=== RESUMO LVS (ultimas 25 linhas de macros/build/lvs_report.txt) ==="
tail -n 25 lvs_report.txt
