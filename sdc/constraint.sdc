# sdc/constraint.sdc
# Restricoes temporais (SDC) para OpenROAD / OpenSTA nos 9 corners (100 MHz nominais)

# Define o clock principal `ro_clk` de 10.0 ns (100 MHz) diretamente na saida do clkbuf_16
create_clock -name ro_clk -period 10.0 [get_pins {u_clk_out_buf/X}]

# Margem de incerteza (jitter/skew estimado) e tempo de transicao nominal da arvore de clock
set_clock_uncertainty 0.25 [get_clocks ro_clk]
set_clock_transition  0.15 [get_clocks ro_clk]

# Atrasos externos padronizados (2.0 ns) relativos a `ro_clk` nos pinos de entrada e saida do chip
set_input_delay  2.0 -clock ro_clk [get_ports {en rst_n ftw[*]}]
set_output_delay 2.0 -clock ro_clk [get_ports {ro_clk nco_out phase_out[*]}]

# Modelo do driver externo nas entradas (buf_2 HD) e carga capacitiva externa nas saidas (50 fF)
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 [get_ports {en rst_n ftw[*]}]
set_load 0.05 [get_ports {ro_clk nco_out phase_out[*]}]
