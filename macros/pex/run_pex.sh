#!/usr/bin/env bash
# ==============================================================================
# macros/pex/run_pex.sh
# Pipeline unificado de PEX (C-only e R+C) + simulacoes ngspice da macro custom:
#   SECAO 1: Extracao PEX (C-only e R+C) via Magic a partir de ../build/*.mag
#   SECAO 2: Simulacao PEX R+C nos 3 corners PVT (TT, SS, FF)
#   SECAO 3: Simulacao PEX R+C de Jitter sob ruido na alimentacao (VDD +/- 50 mV)
#   SECAO 4: Simulacao PEX C-only em TT (comparativo Esquemático vs C vs R+C)
#   SECAO 5: Exportacao das curvas .dat (histerese + oscilacao) para os graficos
# Uso: bash macros/pex/run_pex.sh [--extract]
# ==============================================================================
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

PDK_ROOT="${PDK_ROOT:-/home/paulo/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71}"
PDK="sky130A"
MAGICRC="$PDK_ROOT/$PDK/libs.tech/magic/sky130A.magicrc"
SKYLIB="$PDK_ROOT/$PDK/libs.tech/ngspice/sky130.lib.spice"

mkdir -p out

# === SECAO 1: Extracao PEX via Magic (C-only + R+C) ===
if [[ "${1:-}" == "--extract" || ! -f st_buf_1v8_pex_rc.spice || ! -f ro_custom_macro_pex_rc.spice || ! -f ro_custom_macro_pex_c.spice ]]; then
    echo "=== 1. Extraindo PEX (C-only + R+C) via Magic ==="
    mkdir -p work
    rm -f work/*
    cp ../build/*.mag work/
    (
        cd work
        nix-shell "$HOME/librelane" --run \
            "PDK_ROOT='$PDK_ROOT' PDK='$PDK' magic -dnull -noconsole -rcfile '$MAGICRC' < ../extract_pex.tcl"
    ) > out/magic_pex.log 2>&1
    cp work/st_buf_1v8_pex_rc.spice work/ro_custom_macro_pex_rc.spice work/ro_custom_macro_pex_c.spice .
fi

echo "st_buf_1v8_pex_rc.spice: R=$(grep -c '^R' st_buf_1v8_pex_rc.spice || true) | C=$(grep -c '^C' st_buf_1v8_pex_rc.spice)"
echo "ro_custom_macro_pex_rc.spice: R=$(grep -c '^R' ro_custom_macro_pex_rc.spice || true) | C=$(grep -c '^C' ro_custom_macro_pex_rc.spice)"
echo "ro_custom_macro_pex_c.spice: R=$(grep -c '^R' ro_custom_macro_pex_c.spice || true) | C=$(grep -c '^C' ro_custom_macro_pex_c.spice)"

# === SECAO 2: Simulacao PEX R+C nos 3 corners PVT (TT, SS, FF) ===
run_corner() {
    local label="$1"
    local lib="$2"
    local temp="$3"
    local vdd="$4"
    local vhalf="$5"
    local deck="out/_tmp_pex_${label}.spice"
    local log="out/pex_${label}.log"

    cat > "$deck" << EOF
* PEX R+C Corner $label ($lib, ${temp}C, ${vdd}V)
.lib "$SKYLIB" $lib
.include "$PWD/st_buf_1v8_pex_rc.spice"
.include "$PWD/ro_custom_macro_pex_rc.spice"
.temp $temp

VDD vdd 0 $vdd
VSS vss 0 0

* 1) Histerese DC da celula extraida st_buf_1v8 (R+C)
Vin in_dc 0 PWL(0 0  50n $vdd  100n 0)
XST_DC in_dc out_dc vdd vss st_buf_1v8
Cload_dc out_dc 0 10f

* 2) Anel ro_custom_macro extraido (R+C) com carga nominal de 50 fF (clkbuf_16 + fio)
Ven   en    0 $vdd
Vrstn rst_n 0 PWL(0 0  10n 0  10.1n $vdd)
XRO en rst_n vdd vss ro_clk ro_custom_macro
Cload_ro ro_clk 0 50f

.control
tran 20p 250n
meas tran Vt_plus  FIND v(in_dc) WHEN v(out_dc)=$vhalf RISE=1
meas tran Vt_minus FIND v(in_dc) WHEN v(out_dc)=$vhalf FALL=1
let VH = Vt_plus - Vt_minus
meas tran t1 WHEN v(ro_clk)=$vhalf RISE=5
meas tran t2 WHEN v(ro_clk)=$vhalf RISE=6
let T_ro = t2 - t1
let f_ro = 1 / T_ro
meas tran Idd_avg AVG i(VDD) FROM=80n TO=180n
let P_ro_mW = -Idd_avg * $vdd * 1e3
print Vt_plus Vt_minus VH T_ro f_ro P_ro_mW
quit 0
.endc
.end
EOF

    echo "=== 2. PEX R+C $label ($lib, ${temp}C, ${vdd}V) ==="
    ngspice -b "$deck" > "$log" 2>&1
    grep -iE "^(vt_plus|vt_minus|vh|t_ro|f_ro|p_ro_mw)\s*=" "$log" || { cat "$log"; exit 1; }
    rm -f "$deck"
}

run_corner "nom_tt_025C_1v80" "tt"  "25" "1.80" "0.90"
run_corner "nom_ss_100C_1v60" "ss" "100" "1.60" "0.80"
run_corner "nom_ff_n40C_1v95" "ff" "-40" "1.95" "0.975"

# === SECAO 3: Teste de Jitter PEX R+C sob ruido na alimentacao ===
jitter_deck="out/_tmp_pex_jitter.spice"
jitter_log="out/pex_jitter_tt.log"
cat > "$jitter_deck" << EOF
* PEX R+C Jitter sob Ruido na Alimentacao (VDD = 1.80V +- 50mV @ 17MHz)
.lib "$SKYLIB" tt
.include "$PWD/ro_custom_macro_pex_rc.spice"
.temp 25

VDD vdd 0 SIN(1.80 0.05 17Meg 15n)
VSS vss 0 0

Ven   en    0 1.80
Vrstn rst_n 0 PWL(0 0  10n 0  10.1n 1.80)
XRO en rst_n vdd vss ro_clk ro_custom_macro
Cload_ro ro_clk 0 50f

.control
tran 10p 250n
meas tran r4  WHEN v(ro_clk)=0.90 RISE=4
meas tran r5  WHEN v(ro_clk)=0.90 RISE=5
meas tran r6  WHEN v(ro_clk)=0.90 RISE=6
meas tran r7  WHEN v(ro_clk)=0.90 RISE=7
meas tran r8  WHEN v(ro_clk)=0.90 RISE=8
meas tran r9  WHEN v(ro_clk)=0.90 RISE=9
meas tran r10 WHEN v(ro_clk)=0.90 RISE=10
let T4 = r5  - r4
let T5 = r6  - r5
let T6 = r7  - r6
let T7 = r8  - r7
let T8 = r9  - r8
let T9 = r10 - r9
print T4 T5 T6 T7 T8 T9
quit 0
.endc
.end
EOF

echo "=== 3. PEX R+C JITTER (tt, 25C, VDD = 1.80V +/- 50mV @ 17 MHz) ==="
ngspice -b "$jitter_deck" > "$jitter_log" 2>&1
out_j="$(grep -iE "^t[4-9]\s*=" "$jitter_log" || true)"
echo "$out_j"
echo "$out_j" | awk '{
    v = $3 + 0;
    if (NR == 1 || v < vmin) vmin = v;
    if (NR == 1 || v > vmax) vmax = v;
    sum += v; n++;
} END {
    if (n > 0) {
        avg = sum / n;
        jpp = vmax - vmin;
        printf("T_avg = %.6e s | T_min = %.6e s | T_max = %.6e s | Jitter_pp = %.3f ps (%.2f%%)\n",
               avg, vmin, vmax, jpp * 1e12, (jpp / avg) * 100.0);
    }
}'
rm -f "$jitter_deck"

# === SECAO 4: Simulacao PEX C-only em TT (comparativo C vs R+C) ===
c_deck="out/_tmp_pex_c_only_tt.spice"
cat > "$c_deck" << EOF
* PEX C-only TT (25C, 1.80V, 50fF)
.lib "$SKYLIB" tt
.include "$PWD/ro_custom_macro_pex_c.spice"
.temp 25

VDD vdd 0 1.80
VSS vss 0 0
Ven en 0 1.80
Vrstn rst_n 0 PWL(0 0  10n 0  10.1n 1.80)
XRO en rst_n vdd vss ro_clk ro_custom_macro
Cload_ro ro_clk 0 50f

.control
tran 20p 250n
meas tran t1 WHEN v(ro_clk)=0.90 RISE=5
meas tran t2 WHEN v(ro_clk)=0.90 RISE=6
let T_ro = t2 - t1
let f_ro = 1 / T_ro
meas tran Idd_avg AVG i(VDD) FROM=80n TO=180n
let P_ro_mW = -Idd_avg * 1.80 * 1e3
print T_ro f_ro P_ro_mW
quit 0
.endc
.end
EOF

echo "=== 4. Simulando PEX C-only em TT (ngspice) ==="
ngspice -b "$c_deck" > out/pex_c_only_tt.log 2>&1
grep -iE "^(t_ro|f_ro|p_ro_mw)\s*=" out/pex_c_only_tt.log
rm -f "$c_deck"

# === SECAO 5: Exportacao de formas de onda PEX R+C (.dat) para graficos ===
export_waves() {
    local key="$1"
    local lib="$2"
    local temp="$3"
    local vdd="$4"
    local w_deck="out/_tmp_wave_${key}.spice"

    cat > "$w_deck" << EOF
* Exportacao de formas de onda PEX R+C ($lib, ${temp}C, ${vdd}V)
.lib "$SKYLIB" $lib
.include "$PWD/st_buf_1v8_pex_rc.spice"
.include "$PWD/ro_custom_macro_pex_rc.spice"
.temp $temp

VDD vdd 0 $vdd
VSS vss 0 0

Vin in_dc 0 PWL(0 0  50n $vdd  100n 0)
XST_DC in_dc out_dc vdd vss st_buf_1v8
Cload_dc out_dc 0 10f

Ven en 0 $vdd
Vrstn rst_n 0 PWL(0 0  10n 0  10.1n $vdd)
XRO en rst_n vdd vss ro_clk ro_custom_macro
Cload_ro ro_clk 0 50f

.control
set wr_singlescale
set wr_vecnames
tran 25p 105n
wrdata $PWD/out/wave_st_${key}.dat v(in_dc) v(out_dc)
wrdata $PWD/out/wave_ro_${key}.dat v(rst_n) v(ro_clk)
quit 0
.endc
.end
EOF

    echo "=== 5. Exportando curvas PEX R+C [$key: $lib, ${temp}C, ${vdd}V] ==="
    ngspice -b "$w_deck" > "out/wave_${key}.log" 2>&1
    rm -f "$w_deck"
}

export_waves "tt" "tt"  "25" "1.80"
export_waves "ss" "ss" "100" "1.60"
export_waves "ff" "ff" "-40" "1.95"

echo "=== PEX UNIFICADO CONCLUIDO (logs e .dat em macros/pex/out/) ==="
