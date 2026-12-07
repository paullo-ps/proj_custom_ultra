# `proj_custom_ultra` — NCO Auto-Oscilante de 24 Bits com Macro Schmitt Trigger Full-Custom `1,8 V` (`sky130A`)

Este projeto implementa um **Oscilador Controlado Numericamente (NCO) de 24 bits auto-oscilante** (~100 MHz nominais, sem cristal externo) na tecnologia **SkyWater 130 nm (`sky130A`)**, combinando:
1. Um **bloco gerador de clock full-custom em `1,8 V` (`ro_custom_macro`, `13,50 × 17,60 µm = 237,60 µm²`)**, construído em anel de 5 estágios com célula **Schmitt Trigger própria (`st_buf_1v8`, `14,70 µm²`)** usando apenas transistores *thin-oxide* (`01v8`) sem regras de alta tensão (`hvntm`).
2. Um **núcleo digital de acumulador de fase de 24 bits (`nco_core`)** sintetizado e roteado automaticamente via **LibreLane** na biblioteca **`sky130_fd_sc_hd`** ao redor da macro.

No sign-off final completo (**[`RUN_2026-12-03_14-01-46`](runs/RUN_2026-12-03_14-01-46/final/metrics.json)**, 80/80 estágios), o chip atingiu **`6.715,79 µm²` de die** (**`4.264,09 µm²` de core**, `83,51%` de utilização) com **`0` erros de Magic DRC, `0` KLayout DRC, `0` LVS, `0` XOR, `0` Antena, `0` PDN e `0` violações de timing (STA) nos 9 corners**.

---

## 1. Estrutura Completa do Projeto

```text
projects/proj_custom_ultra/
├── README.md                                # Este guia arquitetural e mapa de arquivos
├── config.json                              # Configuração do fluxo LibreLane (macros, PDN, densidade e SDC)
├── macros/                                  # Tudo referente à macro full-custom `ro_custom_macro`
│   ├── build/                               # Artefatos intermediários do Magic/LVS gerados por build_macro.sh
│   │   ├── *.mag / *.ext                    # Células Magic (st_buf_1v8, subcélulas do anel e extrações)
│   │   ├── st_buf_1v8.{gds,lef}             # Célula unitária Schmitt Trigger 1,8 V isolada (4,90 × 3,00 µm)
│   │   ├── ro_custom_macro_extracted.spice  # Netlist extraída pelo Magic a partir do layout (comparada no LVS)
│   │   └── lvs_report.txt                   # Relatório final do Netgen LVS (63/63 dispositivos equivalentes)
│   ├── gds/
│   │   └── ro_custom_macro.gds              # GDS físico publicado da macro para o LibreLane (13,50 × 17,60 µm)
│   ├── lef/
│   │   └── ro_custom_macro.lef              # LEF físico publicado da macro para o LibreLane
│   ├── lib/
│   │   ├── ro_custom_macro__tt_025C_1v80.lib  # Liberty corner típico (25 °C, 1,80 V)
│   │   ├── ro_custom_macro__ss_100C_1v60.lib  # Liberty corner lento (100 °C, 1,60 V)
│   │   └── ro_custom_macro__ff_n40C_1v95.lib  # Liberty corner rápido (-40 °C, 1,95 V)
│   ├── pex/                                 # Extração PEX unificada (C-only / R+C) e ngspice
│   │   ├── .spiceinit                       # Configuração sky130A (hsa/klu) para ngspice
│   │   ├── extract_pex.tcl                  # Extrai st_buf_1v8 (R+C) + ro_custom_macro (C-only e R+C) em 1 sessão
│   │   ├── run_pex.sh                       # PEX unificado: extração, TT/SS/FF, jitter, C-only e curvas .dat
│   │   ├── tb_ro_custom_pex.spice           # Testbench SPICE interativo/batch pronto para ngspice
│   │   ├── st_buf_1v8_pex_rc.spice          # Netlist R+C extraída da célula unitária (160 R, 97 C)
│   │   ├── ro_custom_macro_pex_c.spice      # Netlist C-only extraída da macro (265 C)
│   │   ├── ro_custom_macro_pex_rc.spice     # Netlist R+C extraída da macro 237,60 µm² (1053 R, 571 C)
│   │   └── out/                             # Logs e arquivos .dat das simulações PEX e jitter
│   └── spice/
│       └── ro_custom_macro_lvs.spice        # Netlist SPICE plana de referência (63 MOSFETs 1,8 V, 33 redes, 5 pinos)
├── rtl/
│   └── nco_ring_custom_1v8/                 # Código RTL do top-level digital
│       ├── nco_params.vh                    # Parâmetros Verilog (`NCO_BITS=24`, `NCO_CLK_MHZ=100`)
│       ├── ro_custom_macro_bb.v             # Stub `(* blackbox *)` da macro para síntese no Yosys
│       ├── comp_nco_core.v                  # Núcleo NCO síncrono (registrador ftw_reg + somador 24 bits)
│       └── comp_nco_ring_custom.v           # Top-level (`nco_ring_custom`): macro + clkbuf_16 + sync reset + core
├── runs/                                    # Execuções LibreLane (última validada: RUN_2026-12-03_14-01-46)
├── scripts/                                 # Orquestradores de build, PnR, validação e gráficos
│   ├── build_macro.sh                       # Orquestra Magic (macros/build/) + Netgen LVS + GDS drc(full)
│   ├── build_ro_custom.tcl                  # Gerador hierárquico Magic Tcl de st_buf_1v8 e ro_custom_macro
│   ├── run_top.sh                           # Executa `librelane --pdk sky130A config.json` dentro do nix-shell
│   ├── plot_results.py                      # Script unificado que gera os 5 PNGs em ../../docs/figs/
│   └── run_validation.sh                    # Pipeline completo pós-layout: PEX + GLS + plot_results.py
├── sdc/
│   └── constraint.sdc                       # Restrições temporais (100 MHz em u_clk_out_buf/X, delays IO, carga)
└── sims/                                    # Simulação Gate-Level Pós-Layout (GLS + SDF)
    ├── ro_custom_macro_behav.v              # Stub comportamental parametrizável (+RO_PERIOD_NS)
    ├── tb_nco_ring_custom_gls.v             # Testbench (24 FTWs 1–50 MHz, FTW=0, en=0, reset)
    ├── run_gls.sh                           # Compila/simula TT, SS, FF (-gspecify -ginterconnect)
    ├── nco_ring_custom.gtkw                 # Preset de sinais para visualização no GTKWave
    └── out/                                 # Logs, .vvp e ondas .vcd (ex.: --gui / --pex)
```

---

## 2. Parte Analógica / Full-Custom (`ro_custom_macro`)

### 2.1 Por que criar um Schmitt Trigger próprio em `1,8 V`?
Na PDK `sky130A`:
- A biblioteca padrão **`sky130_fd_sc_hd` (`1,8 V`)** **não possui** célula Schmitt Trigger nativa.
- A única célula Schmitt pronta do PDK pertence à biblioteca **`sky130_fd_sc_hvl` (`3,3 V`)** (`sky130_fd_sc_hvl__schmittbuf_1`, `5,28 × 4,07 µm = 21,49 µm²` LEF), feita com transistores *thick-oxide* de `5 V` (`L = 0,50 µm`), implante `HVNTM` e resistores internos de difusão HV:
  - Em lógica `1,8 V`, o `schmittbuf_1` causa violações `hvntm.1` no Magic DRC e perde overdrive no corner lento (`1,60 V / 100 °C`), derrubando a frequência para `47 MHz` (`3,87×` de variação PVT no experimento `proj2_hib`).
- A solução em `proj_custom_ultra` foi projetar a célula **`st_buf_1v8`** diretamente em transistores nativos **`1,8 V` (`sky130_fd_pr__nfet_01v8` e `pfet_01v8`, `L = 0,15 µm`)**, mantendo a histerese analógica de 6 transistores + inversor de saída (`MP4/MN4`) em apenas **`4,90 × 3,00 = 14,70 µm²`** (**`-31,6%`** menor que a `schmittbuf_1` HVL).

### 2.2 Anatomia da Célula Unitária `st_buf_1v8` (`14,70 µm²`)
Construída por `build_st_buf_content` em [`scripts/build_ro_custom.tcl`](scripts/build_ro_custom.tcl):
- **Pilha principal (`nf=2`, difusão compartilhada em `x = 0,15..2,27`):**
  - Pull-up: `MP1` e `MP2` com `W = 1,68 µm` divididos em **`2 × 0,84 µm`** (`L = 0,15 µm`), conectando `VPWR → s0_mp → s0_yn`.
  - Pull-down: `MN1` e `MN2` com `W = 0,84 µm` divididos em **`2 × 0,42 µm`** (`L = 0,15 µm`), conectando `VGND → s0_mn → s0_yn`.
- **Feedback de histerese (ilha `x = 2,54..3,28`, razão `2:1` preservada):**
  - `MP3` (`W = 0,84 µm`, `L = 0,15 µm`) conectado de `s0_mp` para `VGND` (via descida `met1` em `x = 4,61`, eliminando faixa lateral vazia).
  - `MN3` (`W = 0,42 µm`, `L = 0,15 µm`, largura mínima `sky130`) conectado de `s0_mn` para `VPWR` (via `met2` em `x = 3,14`).
- **Estágio de saída inversor (ilha `x = 3,55..4,75`):**
  - `MP4` (`nf=2`: `2 × 0,63 = 1,26 µm`, `L = 0,15 µm`) e `MN4` (`W = 0,63 µm`, `L = 0,15 µm`), restaurando lógica não inversora de `A` (`nRi`) para `X` (`nR`).
- **Passo físico:** grupos separados no mínimo absoluto de **`diff.2` (`0,27 µm`)** e gates com contato a **`0,46 µm`** de passo.

### 2.3 Topologia do Anel e Hierarquia (`ro_custom_macro`, `237,60 µm²`, 63 MOSFETs)
Conforme [`macros/spice/ro_custom_macro_lvs.spice`](macros/spice/ro_custom_macro_lvs.spice):
- **Estágio 0 (linha inferior `y = 0..3,60 µm`, orientação `N`):** `nand3_dly_1v8` (`L = 0,50 µm`, funde o controle `en & rst_n` com a realimentação `n4` evitando estados `'X'` na partida) → `moscap_row0_1v8` (`nfet_01v8` `W = 2,20 µm, L = 2,00 µm` acoplado a `VGND`) → `st_buf_1v8_row0`.
- **Estágios 1 a 4 (empilhamento alternado `FS / N / FS / N` de `3,00 µm` por fileira):** cada estágio contém `inv_dly_1v8` (`pfet 0,84/0,50` + `nfet 0,42/0,50`) → `moscap_1v8` (`2,20/2,00`) → `st_buf_1v8_core`. O espelhamento funde os trilhos horizontais `met1` + *substrate/well taps* (`y = 0,00 / 6,60 / 12,60` em `VGND`; `y = 3,60 / 9,60 / 15,60` em `VPWR`) e os poços `nwell`, eliminando canais vazios entre fileiras.
- **Buffer de saída dividido em duas fileiras sem esticar a macro:** `buf_inv1_1v8` (`0,84 / 0,42`, no fim da fileira 3) seguido por `buf_inv2_1v8` (`nf=2`, total `3,36 / 1,68`, no fim da fileira 2), entregando `ro_clk` na borda leste (`x = 12,42..13,50, y = 9,24..10,04`).
- **Hierarquia & Pontes `met3`:** Todas as subcélulas mantêm seus próprios `nwell` internos e são preservadas na hierarquia GDS (`Cells` no KLayout). As conexões `n0` e `n2` cruzam as descidas `met2` de `VPWR` por pequenas pontes em `met3`; a malha PDN interna usa troncos verticais `met4` (`VGND` em `0,00..1,60`, `VPWR` em `11,32..12,92`) e barras horizontais `met4` nos trilhos.

### 2.4 Fluxo de Geração e Sign-off da Macro ([`scripts/build_macro.sh`](scripts/build_macro.sh))
1. **Etapa 1 — Magic Batch (`build_ro_custom.tcl`):** desenha `st_buf_1v8`, gera as subcélulas e monta `ro_custom_macro`, checa DRC nativo, exporta `.mag`, `.gds`, `.lef -hide` em `macros/build/` e faz extração LVS plana em memória (`ro_flat_tmp` → `macros/build/ro_custom_macro_extracted.spice`).
2. **Etapa 2 — Netgen LVS:** compara `macros/build/ro_custom_macro_extracted.spice` com `macros/spice/ro_custom_macro_lvs.spice` usando `sky130A_setup.tcl` (que mescla dedos paralelos `nf=2`), exigindo **`Circuits match uniquely`** (`63/63` dispositivos: `29 pfet_01v8` + `34 nfet_01v8`, `33/33` redes, `5/5` pinos).
3. **Etapa 3 — Validação Pós-GDS (`drc(full)`):** relê `macros/build/ro_custom_macro.gds` no Magic com `drc style drc(full)` (idêntico ao check do LibreLane) para garantir **`0` erros pós-GDS** antes de publicar em `macros/gds/` e `macros/lef/`.

---

## 3. Parte Digital Top-Level e Integração PnR (`rtl/`, `macros/lib/`, `sdc/`, `config.json`)

### 3.1 RTL e Estratégia de Clock
- **[`rtl/nco_ring_custom_1v8/nco_params.vh`](rtl/nco_ring_custom_1v8/nco_params.vh):** define `NCO_BITS = 24`, `NCO_CLK_MHZ = 100`, resultando em passo de sintonia $\Delta f = f_{\text{RO}} / 2^{24} \approx 5{,}96\text{ Hz}$ a `100 MHz`.
- **[`rtl/nco_ring_custom_1v8/ro_custom_macro_bb.v`](rtl/nco_ring_custom_1v8/ro_custom_macro_bb.v):** declara `ro_custom_macro` com `(* blackbox *)` para que o Yosys preserve a instância `u_ro_macro` intacta e o LibreLane use o `.lef`/`.gds`/`.lib` físicos no OpenROAD/Magic/KLayout.
- **[`rtl/nco_ring_custom_1v8/comp_nco_ring_custom.v`](rtl/nco_ring_custom_1v8/comp_nco_ring_custom.v):**
  - Instancia `u_ro_macro`, cuja saída `ro_clk_macro` entra em uma instância fixa de alta capacidade de carga (**`(* keep = "true" *) sky130_fd_sc_hd__clkbuf_16 u_clk_out_buf`**) gerando o clock global `ro_clk_int`.
  - Implementa uma **ponte única de reset (`nco_rst_hold`, 2 FFs)**: como `ro_custom_macro` congela quando `rst_n = 0`, os registradores têm asserção **assíncrona** (`negedge rst_n`) e liberação **síncrona** após 2 bordas de `ro_clk_int` (`nco_rst_n = rst_n & nco_rst_hold[1]`).
- **[`rtl/nco_ring_custom_1v8/comp_nco_core.v`](rtl/nco_ring_custom_1v8/comp_nco_core.v):** registrador síncrono de sintonia `ftw_reg[23:0]` + acumulador de fase `phase_reg <= phase_reg + ftw_reg`, com saída quadrada no MSB (`nco_out = phase_reg[23]`) e fase completa exposta em `phase_out[23:0]`.

### 3.2 Bibliotecas Liberty e Restrições (`macros/lib/` e `sdc/constraint.sdc`)
- **`macros/lib/ro_custom_macro__*.lib`:** arquivos Liberty dos 3 corners PVT (`nom_tt_025C_1v80`, `nom_ss_100C_1v60`, `nom_ff_n40C_1v95`), marcando `is_macro_cell : true`, área `237.600` e capacitâncias de entrada/saída dos pinos `en`, `rst_n`, `ro_clk`. Por ser uma fonte de clock auto-oscilante analógica, não define arcos digitais de timing/potência no OpenSTA (o clock nasce no pino de saída de `u_clk_out_buf`). *(Nota: no ambiente atual, `ro_custom_macro__ff_n40C_1v95.lib` possui restrição de leitura/gravação direta por permissão de sistema e não foi editado para comentários, mantendo-se com `area : 237.600` aplicada anteriormente via `sed`.)*
- **[`sdc/constraint.sdc`](sdc/constraint.sdc):** define `create_clock -name ro_clk -period 10.0 [get_pins {u_clk_out_buf/X}]` (100 MHz), `uncertainty = 0,25 ns`, `transition = 0,15 ns`, `input/output delay = 2,0 ns`, `driving_cell = sky130_fd_sc_hd__buf_2` e `set_load = 0,05 pF`.

### 3.3 Configuração do LibreLane ([`config.json`](config.json))
*(O formato JSON padrão não aceita comentários inline; por isso todas as chaves de `config.json` são documentadas abaixo sem alterar a sintaxe válida exigida pelo LibreLane.)*

| Chave em `config.json` | Valor | Função no Fluxo LibreLane |
|---|---|---|
| `DESIGN_NAME` | `"nco_ring_custom"` | Módulo top-level em `comp_nco_ring_custom.v` |
| `PDK` / `STD_CELL_LIBRARY` | `"sky130A"` / `"sky130_fd_sc_hd"` | Tecnologia 130 nm e células digitais densas `1,8 V` |
| `VERILOG_FILES` | `["dir::rtl/nco_ring_custom_1v8/ro_custom_macro_bb.v", ...]` | Stub da macro + NCO + wrapper top-level |
| `VERILOG_DEFINES` | `["SYNTHESIS"]` | Habilita diretivas de síntese (ex.: `blackbox` / atributos) |
| `MACROS.ro_custom_macro.instances.u_ro_macro` | `location: [5.52, 10.88]`, `orientation: "N"` | Fixa a macro no canto inferior esquerdo do core |
| `MACROS.ro_custom_macro.{gds,lef,lib}` | `dir::macros/gds/...`, `dir::macros/lef/...`, `dir::macros/lib/*.lib` | Aponta views físicas e Liberty por corner |
| `FP_PDN_MACRO_HOOKS` | `["u_ro_macro VPWR VGND VPWR VGND"]` | Liga os pinos de alimentação da macro à grade PDN do chip |
| `FP_PDN_VPITCH` / `HPITCH` / `VOFFSET` / `HOFFSET` | `10.0` / `10.0` / `4.0` / `4.0` | Alinha as listras `met5`/`met4` exatamente sobre os troncos da macro |
| `CLOCK_PORT` / `CLOCK_PERIOD` / `RUN_CTS` | `""` / `10.0` / `false` | Clock gerado internamente (sem pino externo nem CTS; `clkbuf_16` distribui) |
| `PNR_SDC_FILE` / `SIGNOFF_SDC_FILE` | `"dir::sdc/constraint.sdc"` | Constraints usadas no PnR e STA pós-P&R |
| `SYNTH_STRATEGY` | `"AREA 1"` | Prioriza mínima área lógica do acumulador de 24 bits |
| `FP_SIZING` / `FP_CORE_UTIL` / `PL_TARGET_DENSITY_PCT` | `"relative"` / `68` / `68` *(linha 49)* | Compacta o core ao limite seguro (`83,51%` final) sem estourar DPL |
| `FP_MACRO_HORIZONTAL_HALO` / `VERTICAL_HALO` | `0.5` / `0.5` | Reduz margem ao redor da macro mantendo espaço limpo para roteamento dos pinos |

---

## 4. Resultados Verificados de Sign-Off (`RUN_2026-12-03_14-01-46`)

| Categoria | Resultado Medido |
|---|---|
| **Dimensão `st_buf_1v8`** | `4,90 × 3,00 µm` = **`14,70 µm²`** (`0` DRC) |
| **Dimensão `ro_custom_macro`** | `13,50 × 17,60 µm` = **`237,60 µm²`** (`0` DRC `.mag`, `0` DRC `GDS drc(full)`, LVS `63/63` / `33/33` nets) |
| **Área do Die / Core (Top)** | Die **`6.715,79 µm²`** (`76,765 × 87,485 µm`) · Core **`4.264,09 µm²`** (`65,32 × 65,28 µm`, 24 rows, **`83,51%`** util.) |
| **Composição & Roteamento** | `294` stdcells + `1` macro + `228` fills (`523` instâncias) · `5.063 µm` fios · `1.598` vias · `0` route DRC |
| **Sign-Off Físico Completo** | `0` Magic DRC · `0` KLayout DRC · `0` Illegal Overlap · `0` XOR · `0` LVS · `0` Antena · `0` PDN (`IR 6,99 / 9,23 µV`) |
| **OpenSTA (9 corners @ 100 MHz)** | **0 violações** (Setup/Hold/Slew/Cap/Fanout): pior Setup **`+1,715 ns`** (`max_ss`, R2R `+3,338 ns`), pior Hold **`+0,132 ns`** (`min_ff`) |
| **Potência Digital OpenSTA (`hd`)** | `91,50 µW` (`nom_tt`: `51,49 µW` int + `40,01 µW` sw + `1,79 nW` leak) · `74,82 µW` (`nom_ss`) · `106,36 µW` pico (`max_ff`) |
| **GLS + SDF (`Icarus 13.0`)** | **30/30 PASS** nos 3 corners (`TT`, `SS`, `FF`) a `100 MHz` (**`90/90`**) e também nos períodos PEX reais (`87/87`, `0` SDF errors, `0` `X`) |
| **PEX `ngspice` (`237,60 µm²`)** | `tt`: `f_ro = 88,96 MHz` R+C (`87,12 MHz` C-only), `VH = 0,509 V`, `P_ro = 125,81 µW` (`15 fF` real) / `137,68 µW` (`50 fF`), jitter `10,43%` · `ss`: `50,51 MHz`, `VH = 0,550 V`, `57,79 µW` · `ff`: `134,77 MHz`, `VH = 0,468 V`, `258,28 µW` |

### Visualizações de Layout (KLayout)
- **Célula unitária `st_buf_1v8` (`14,70 µm²`):** `../../docs/figs/klayout_st_buf_1v8.jpg`
- **Macro `ro_custom_macro` (`237,60 µm²`):** `../../docs/figs/klayout_ro_custom_macro.png`
- **Top completo `nco_ring_custom` (`6.715,79 µm²`):** `../../docs/figs/klayout_nco_ring_custom.png`

---

## 5. Reprodução no Terminal

Todos os comandos abaixo partem da raiz do projeto (`projects/proj_custom_ultra`):

```bash
cd ~/Downloads/Microeletronica-Residencia/projects/proj_custom_ultra

# 1) Gerar macro full-custom + validar Netgen LVS + checar GDS em drc(full)
bash scripts/build_macro.sh

# 2) Rodar fluxo completo LibreLane top-level (sky130_fd_sc_hd + ro_custom_macro)
bash scripts/run_top.sh

# 3) Validação pós-layout completa (PEX C-only/R+C + GLS+SDF nos 3 corners + 5 figuras PNG)
bash scripts/run_validation.sh            # ou `--extract` (refaz Magic PEX) / `--plots` (só PNGs)

# 4) Opcional: rodar etapas de verificação isoladamente
bash macros/pex/run_pex.sh --extract      # Apenas PEX (Magic + ngspice TT/SS/FF, jitter, C-only, .dat)
bash sims/run_gls.sh                      # Apenas GLS+SDF (ou `bash sims/run_gls.sh --pex --gui`)
python3 scripts/plot_results.py           # Apenas os 5 gráficos em ../../docs/figs/ (`--pex` ou `--gls`)
cd macros/pex && ngspice tb_ro_custom_pex.spice  # Testbench interativo no ngspice
```
