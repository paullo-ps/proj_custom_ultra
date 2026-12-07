// rtl/nco_ring_custom_1v8/nco_params.vh
// Constantes globais de parametrizacao do NCO auto-oscilante (24 bits @ 100 MHz)

`ifndef NCO_PARAMS_VH
`define NCO_PARAMS_VH

// Largura do acumulador de fase e da palavra de sintonia FTW (resolucao = f_clk / 2^24 ~= 5.96 Hz)
`define NCO_BITS    24
// Frequencia nominal alvo do Ring Oscillator interno em MHz e Hz
`define NCO_CLK_MHZ 100
`define NCO_CLK_HZ  100000000

`endif
