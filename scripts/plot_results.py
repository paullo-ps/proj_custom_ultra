#!/usr/bin/env python3
"""Gera todos os graficos pos-layout (PEX + GLS+SDF) em docs/figs/."""

import argparse
from pathlib import Path
import re
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

# === SECAO 1: Configuracao de caminhos e estilo global ===
SCRIPTS_DIR = Path(__file__).resolve().parent
PROJ_DIR = SCRIPTS_DIR.parent
REPO_ROOT = PROJ_DIR.parent.parent

PEX_OUT = PROJ_DIR / "macros" / "pex" / "out"
SIMS_OUT = PROJ_DIR / "sims" / "out"
FIGS_DIR = REPO_ROOT / "docs" / "figs"
FIGS_DIR.mkdir(parents=True, exist_ok=True)

plt.rcParams.update({
    "font.size": 10,
    "axes.titlesize": 11.5,
    "axes.titleweight": "bold",
    "axes.labelsize": 10,
    "legend.fontsize": 9,
    "figure.dpi": 300,
    "axes.grid": True,
    "grid.alpha": 0.25,
})


# === SECAO 2: Parsers auxiliares (ngspice, log GLS e VCD) ===
def load_wrdata(path: Path) -> np.ndarray:
    """Le arquivo gerado por `wrdata` do ngspice (pulando eventual cabecalho)."""
    rows = []
    for line in path.read_text().splitlines():
        s = line.strip()
        if not s:
            continue
        try:
            rows.append([float(x) for x in s.split()])
        except ValueError:
            continue
    return np.array(rows, dtype=float)


def parse_meas_log(path: Path) -> dict[str, float]:
    """Extrai variaveis medidas (`chave = valor`) dos logs do ngspice."""
    out = {}
    for line in path.read_text().splitlines():
        m = re.match(r"^\s*([A-Za-z0-9_]+)\s*=\s*([+-]?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\s*$", line)
        if m:
            out[m.group(1).lower()] = float(m.group(2))
    return out


def parse_gls_log(path: Path) -> list[dict]:
    """Extrai os 24 pontos FTW do log GLS+SDF."""
    pts = []
    pat = re.compile(
        r"\[PASS\]\s+\d+\)\s+([0-9.]+)\s+MHz\s+\|\s+FTW=0x[0-9a-fA-F]+\s+\(\s*(\d+)\)\s+\|\s+"
        r"f_esp=\s*([0-9.]+)\s+MHz\s+\|\s+f_med=\s*([0-9.]+)\s+MHz\s+\|\s+err=\s*([0-9.]+)%\s+\|\s+"
        r"T_min/max=\s*([0-9.]+)/\s*([0-9.]+)\s+ns\s+\(Jpp=\s*([0-9.]+)\s+ns\)"
    )
    for line in path.read_text().splitlines():
        m = pat.search(line)
        if m:
            pts.append({
                "target_mhz": float(m.group(1)),
                "ftw": int(m.group(2)),
                "f_esp": float(m.group(3)),
                "f_med": float(m.group(4)),
                "err_pct": float(m.group(5)),
                "jpp_ns": float(m.group(8)),
            })
    return pts


def load_nco_out_events(vcd_path: Path) -> list[tuple[float, int]]:
    """Extrai transicoes de `dut.nco_out` do VCD gerado pelo GLS+SDF."""
    code_nco = None
    events = []
    with vcd_path.open() as f:
        in_dut = False
        for line in f:
            s = line.strip()
            if s == "$scope module dut $end":
                in_dut = True
            elif s == "$upscope $end" and in_dut:
                in_dut = False
            elif in_dut and s.startswith("$var") and " nco_out " in s:
                code_nco = s.split()[3]
            if s == "$enddefinitions $end":
                break
        cur_t = 0
        for line in f:
            if line.startswith("#"):
                cur_t = int(line[1:])
            else:
                s = line.strip()
                if len(s) >= 2 and s[1:] == code_nco and s[0] in ("0", "1"):
                    events.append((cur_t / 1e3, int(s[0])))
    if code_nco is None or not events:
        raise RuntimeError(f"Nao foi possivel extrair eventos de dut.nco_out em {vcd_path}.")
    return events


def compute_fft(events: list[tuple[float, int]], t_start_ns: float, t_end_ns: float):
    """Reamostra o sinal binario em grade uniforme e calcula o espectro FFT em dBc."""
    t0 = t_start_ns + 60.0
    t1 = t_end_ns - 10.0
    dt_ns = 1.0  # fs = 1000 MHz
    t_grid = np.arange(t0, t1, dt_ns)
    times = np.array([e[0] for e in events])
    vals = np.array([e[1] for e in events])
    idx = np.searchsorted(times, t_grid, side="right") - 1
    sig = vals[idx].astype(float)
    sig = sig - np.mean(sig)
    win = np.hanning(len(sig))
    n_fft = 16384
    spec = np.abs(np.fft.rfft(sig * win, n=n_fft))
    freqs = np.fft.rfftfreq(n_fft, d=dt_ns * 1e-9) / 1e6
    db = 20.0 * np.log10(spec / np.max(spec) + 1e-12)
    return freqs, db


# === SECAO 3: Graficos PEX da macro (histerese, oscilacao PVT e C vs R+C) ===
def plot_histerese():
    corners = [
        ("tt", "TT (25 °C, 1,80 V)", "#1f77b4", 1.80),
        ("ss", "SS (100 °C, 1,60 V)", "#d62728", 1.60),
        ("ff", "FF (-40 °C, 1,95 V)", "#2ca02c", 1.95),
    ]
    log_map = {
        "tt": PEX_OUT / "pex_nom_tt_025C_1v80.log",
        "ss": PEX_OUT / "pex_nom_ss_100C_1v60.log",
        "ff": PEX_OUT / "pex_nom_ff_n40C_1v95.log",
    }
    fig, axes = plt.subplots(1, 3, figsize=(13.2, 4.2), sharey=True)

    for ax, (key, title, color, vdd) in zip(axes, corners):
        wave = load_wrdata(PEX_OUT / f"wave_st_{key}.dat")
        meas = parse_meas_log(log_map[key])
        t_ns = wave[:, 0] * 1e9
        vin = wave[:, 1]
        vout = wave[:, 2]

        up = t_ns <= 50.0
        dn = (t_ns > 50.0) & (t_ns <= 100.0)

        ax.plot(vin[up], vout[up], color=color, lw=2.0, label="Subida ($0 \\to V_{DD}$)")
        ax.plot(vin[dn], vout[dn], color=color, lw=1.8, ls="--", label="Descida ($V_{DD} \\to 0$)")

        vtp = meas.get("vt_plus", np.nan)
        vtm = meas.get("vt_minus", np.nan)
        vh = meas.get("vh", vtp - vtm)
        vhalf = vdd / 2.0

        ax.axhline(vhalf, color="gray", ls=":", lw=1.0)
        ax.plot([vtm, vtp], [vhalf, vhalf], "o", color="black", ms=5, zorder=5)
        ax.annotate(
            f"$V_{{t+}} = {vtp:.3f}$ V\n$V_{{t-}} = {vtm:.3f}$ V\n$V_H = {vh:.3f}$ V",
            xy=(vtp, vhalf),
            xytext=(0.08 * vdd, 0.72 * vdd),
            fontsize=8.5,
            bbox=dict(boxstyle="round,pad=0.3", fc="white", ec=color, alpha=0.92),
        )
        ax.set_title(title)
        ax.set_xlabel("$V_{in}$ (V)")
        ax.set_xlim(0, 2.05)
        ax.set_ylim(-0.08, 2.05)
        ax.legend(loc="lower right", frameon=True)

    axes[0].set_ylabel("$V_{out}$ (V)")
    #fig.suptitle("Histerese Pós-Layout PEX R+C — Célula Unitária st_buf_1v8 (14,70 µm², 160 R / 97 C)", fontweight="bold")
    fig.tight_layout()
    out_path = FIGS_DIR / "pex_st_histerese_pvt.png"
    fig.savefig(out_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Gerado: {out_path}")


def plot_ro_oscilacao():
    corners = [
        ("ff", "FF (-40 °C, 1,95 V) — 134,77 MHz (T = 7,42 ns)", "#2ca02c"),
        ("tt", "TT (25 °C, 1,80 V) — 88,96 MHz (T = 11,24 ns)", "#1f77b4"),
        ("ss", "SS (100 °C, 1,60 V) — 50,51 MHz (T = 19,80 ns)", "#d62728"),
    ]
    fig, axes = plt.subplots(3, 1, figsize=(11.5, 6.4), sharex=True)

    for ax, (key, title, color) in zip(axes, corners):
        wave = load_wrdata(PEX_OUT / f"wave_ro_{key}.dat")
        t_ns = wave[:, 0] * 1e9
        v_rst = wave[:, 1]
        v_clk = wave[:, 2]

        mask = t_ns <= 75.0
        ax.plot(t_ns[mask], v_clk[mask], color=color, lw=1.7, label="ro_clk (PEX R+C, 50 fF)")
        ax.plot(t_ns[mask], v_rst[mask], color="#555555", lw=1.1, ls="--", label="rst_n")
        ax.set_title(title, loc="left", fontsize=10)
        ax.set_ylabel("Tensão (V)")
        ax.set_ylim(-0.15, 2.15)
        ax.legend(loc="upper right", ncol=2, frameon=True)

    axes[-1].set_xlabel("Tempo (ns)")
    axes[-1].set_xlim(0, 75.0)
    #fig.suptitle("Partida e Oscilação Pós-Layout PEX R+C — Macro ro_custom_macro (237,60 µm², 1.053 R / 571 C)", fontweight="bold")
    fig.tight_layout()
    out_path = FIGS_DIR / "pex_ro_oscilacao_pvt.png"
    fig.savefig(out_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Gerado: {out_path}")


def plot_comparativo_pex():
    m_sch = {"tt": 103.44, "ss": 59.73, "ff": 156.06}
    c_only_log = parse_meas_log(PEX_OUT / "pex_c_only_tt.log")
    tt_rc = parse_meas_log(PEX_OUT / "pex_nom_tt_025C_1v80.log")
    ss_rc = parse_meas_log(PEX_OUT / "pex_nom_ss_100C_1v60.log")
    ff_rc = parse_meas_log(PEX_OUT / "pex_nom_ff_n40C_1v95.log")

    f_c_only = c_only_log["f_ro"] / 1e6
    p_c_only = c_only_log["p_ro_mw"] * 1e3
    f_rc = {"tt": tt_rc["f_ro"] / 1e6, "ss": ss_rc["f_ro"] / 1e6, "ff": ff_rc["f_ro"] / 1e6}
    p_rc = {"tt": tt_rc["p_ro_mw"] * 1e3, "ss": ss_rc["p_ro_mw"] * 1e3, "ff": ff_rc["p_ro_mw"] * 1e3}

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12.0, 4.6))

    stages = ["Esquemático\n(LVS 63 FETs)", "PEX C-only\n(265 C)", "PEX R+C\n(1.053 R + 571 C)"]
    freqs_tt = [m_sch["tt"], f_c_only, f_rc["tt"]]
    colors_1 = ["#4c78a8", "#f58518", "#e45756"]
    bars1 = ax1.bar(stages, freqs_tt, color=colors_1, width=0.52)
    ax1.axhline(100.0, color="gray", ls="--", lw=1.0, label="Alvo nominal (100 MHz)")
    for b, val in zip(bars1, freqs_tt):
        delta = ((val - m_sch["tt"]) / m_sch["tt"]) * 100.0
        txt = f"{val:.2f} MHz" if abs(delta) < 1e-3 else f"{val:.2f} MHz\n({delta:+.1f}%)"
        ax1.text(b.get_x() + b.get_width() / 2, val + 2.0, txt, ha="center", va="bottom", fontsize=8.8, fontweight="bold")
    ax1.set_ylim(0, 122)
    ax1.set_ylabel("Frequência $f_{ro}$ em TT (MHz)")
    ax1.set_title("Impacto Separado de C vs. R+C em TT (25 °C, 1,80 V)")
    ax1.legend(loc="lower right")

    x = np.arange(3)
    w = 0.34
    lbls = ["SS\n(100 °C, 1,60 V)", "TT\n(25 °C, 1,80 V)", "FF\n(-40 °C, 1,95 V)"]
    vals_sch = [m_sch["ss"], m_sch["tt"], m_sch["ff"]]
    vals_rc = [f_rc["ss"], f_rc["tt"], f_rc["ff"]]
    b_sch = ax2.bar(x - w / 2, vals_sch, w, label="Esquemático (proj_custom)", color="#72b7b2")
    b_rc = ax2.bar(x + w / 2, vals_rc, w, label="PEX R+C Final (237,60 µm²)", color="#e45756")
    for b in list(b_sch) + list(b_rc):
        v = b.get_height()
        ax2.text(b.get_x() + b.get_width() / 2, v + 2.5, f"{v:.1f}", ha="center", va="bottom", fontsize=8.5)
    ax2.set_xticks(x)
    ax2.set_xticklabels(lbls)
    ax2.set_ylim(0, 180)
    ax2.set_ylabel("Frequência $f_{ro}$ (MHz)")
    ax2.set_title("Espalhamento PVT: Esquemático vs. PEX R+C Final")
    ax2.legend(loc="upper left")

    fig.tight_layout()
    out_path = FIGS_DIR / "pex_comparativo_esquematico_c_rc.png"
    fig.savefig(out_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Gerado: {out_path} (C-only TT: {f_c_only:.2f} MHz, {p_c_only:.2f} uW | R+C TT: {f_rc['tt']:.2f} MHz, {p_rc['tt']:.2f} uW)")


# === SECAO 4: Graficos GLS+SDF do top-level (linearidade 24 FTWs e FFT) ===
def plot_gls_linearidade():
    pts = parse_gls_log(SIMS_OUT / "gls_nom_tt_025C_1v80.log")
    if not pts:
        raise RuntimeError("Nao foi possivel extrair os 24 pontos do log GLS.")

    ftws_m = np.array([p["ftw"] / 1e6 for p in pts])
    f_esp = np.array([p["f_esp"] for p in pts])
    f_med = np.array([p["f_med"] for p in pts])
    err_pct = np.array([p["err_pct"] for p in pts])
    jpp = np.array([p["jpp_ns"] for p in pts])

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10.8, 6.4), sharex=True, gridspec_kw={"height_ratios": [2.2, 1.2]})

    ax1.plot(ftws_m, f_esp, "-", color="#4c78a8", lw=1.8, label="Curva Teórica $f = (FTW / 2^{24}) \\cdot 100\\text{ MHz}$")
    ax1.scatter(ftws_m, f_med, color="#e45756", s=38, zorder=5, label="Medição GLS + SDF (nco_ring_custom, TT)")
    ax1.set_ylabel("Frequência de Saída (MHz)")
    #ax1.set_title("Linearidade de Sintonia (24 FTWs) e Jitter Determinístico — GLS + SDF (RUN_2026-12-03_14-01-46)")
    ax1.legend(loc="upper left")

    colors_j = ["#2ca02c" if j < 1.0 else "#f58518" for j in jpp]
    ax2.bar(ftws_m, jpp, width=0.18, color=colors_j, alpha=0.88)
    leg_patches = [
        Patch(facecolor="#f58518", alpha=0.88, label="Jitter pk-pk = 10 ns (FTW fracionário)"),
        Patch(facecolor="#2ca02c", alpha=0.88, label="Jitter pk-pk = 0 ns (divisor exato)"),
    ]
    ax2_r = ax2.twinx()
    ax2_r.plot(ftws_m, err_pct, "o--", color="#1f77b4", ms=4, lw=1.2, label="Erro médio de janela (%)")
    ax2.set_ylabel("$J_{pp}$ em nco_out (ns)")
    ax2_r.set_ylabel("Erro médio (%)")
    ax2.set_ylim(0, 13.0)
    ax2_r.set_ylim(0, 0.8)
    ax2.set_xlabel("FTW ($\\times 10^6$ — de $167.772$ [1 MHz] a $8.388.608$ [50 MHz])")
    ax2.legend(handles=leg_patches, loc="upper left", ncol=2, fontsize=8.5)
    ax2_r.legend(loc="upper right", fontsize=8.5)

    fig.tight_layout()
    out_path = FIGS_DIR / "gls_linearidade_24ftws.png"
    fig.savefig(out_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Gerado: {out_path}")


def plot_gls_espectro_fft():
    vcd_path = SIMS_OUT / "nco_ring_custom_gls_nom_tt_025C_1v80.vcd"
    events = load_nco_out_events(vcd_path)
    cases = [
        ("25,00 MHz — Divisor Exato (FTW = 4.194.304 = 2^22)", 37801.19, 39121.19, "#2ca02c"),
        ("14,80 MHz — FTW Fracionário (FTW = 2.483.028)", 30571.19, 32261.19, "#1f77b4"),
        ("22,33 MHz — FTW Fracionário (FTW = 3.746.912)", 36411.19, 37801.19, "#e45756"),
    ]

    fig, axes = plt.subplots(3, 1, figsize=(11.2, 7.2), sharex=True, sharey=True)
    for ax, (title, t0, t1, color) in zip(axes, cases):
        freqs, db = compute_fft(events, t0, t1)
        mask = (freqs >= 1.5) & (freqs <= 50.0)
        fb = freqs[mask]
        dbb = db[mask]
        pk = int(np.argmax(dbb))
        f_fund = fb[pk]
        spur_mask = np.abs(fb - f_fund) > 2.5
        sp_idx = int(np.argmax(dbb[spur_mask]))
        f_spur = fb[spur_mask][sp_idx]
        db_spur = dbb[spur_mask][sp_idx]
        sfdr = -db_spur

        ax.plot(fb, dbb, color=color, lw=1.4)
        ax.plot(f_fund, dbb[pk], "o", color="black", ms=5)
        ax.plot(f_spur, db_spur, "s", color="#d62728", ms=5)
        ax.annotate(
            f"Fundamental: {f_fund:.2f} MHz (0 dBc)\nMaior spur in-band: {db_spur:.2f} dBc @ {f_spur:.2f} MHz\nSFDR (1,5–50 MHz) = {sfdr:.2f} dBc",
            xy=(f_spur, db_spur),
            xytext=(1.8, -60.5),
            fontsize=8.6,
            bbox=dict(boxstyle="round,pad=0.3", fc="white", ec=color, alpha=0.92),
        )
        ax.set_title(title, loc="left", fontsize=10)
        ax.set_ylabel("Magnitude (dBc)")
        ax.set_ylim(-68, 5)

    axes[-1].set_xlabel("Frequência (MHz) — Banda de Nyquist ($0$ a $f_{ro}/2 = 50$ MHz)")
    axes[-1].set_xlim(1.5, 50.0)
    #fig.suptitle("Espectro FFT Real de nco_out (1 bit MSB) no VCD GLS+SDF (TT): Divisor Exato vs. FTWs Fracionários", fontweight="bold")
    fig.tight_layout()
    out_path = FIGS_DIR / "gls_espectro_fft_sfdr.png"
    fig.savefig(out_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Gerado: {out_path}")


# === SECAO 5: Ponto de entrada CLI (--pex, --gls ou tudo por padrao) ===
def main():
    parser = argparse.ArgumentParser(description="Gera graficos pos-layout (PEX e GLS+SDF) em docs/figs/.")
    parser.add_argument("--pex", action="store_true", help="Gera apenas os 3 graficos PEX.")
    parser.add_argument("--gls", action="store_true", help="Gera apenas os 2 graficos GLS+SDF.")
    args = parser.parse_args()

    run_all = not args.pex and not args.gls
    if run_all or args.pex:
        plot_histerese()
        plot_ro_oscilacao()
        plot_comparativo_pex()
    if run_all or args.gls:
        plot_gls_linearidade()
        plot_gls_espectro_fft()


if __name__ == "__main__":
    main()
    