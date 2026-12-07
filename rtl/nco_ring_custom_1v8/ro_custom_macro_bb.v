// rtl/nco_ring_custom_1v8/ro_custom_macro_bb.v
// Stub de caixa-preta (blackbox) da hard-macro full-custom `ro_custom_macro` (13.50 x 17.60 um).
// Instrui o Yosys a preservar a instancia sem tentar sintetizar o laco do anel;
// a implementacao fisica vem de ../../macros/gds/ro_custom_macro.gds, .lef e ../../macros/lib/ro_custom_macro__*.lib.

(* blackbox *)
module ro_custom_macro (
    input  wire en,     // Habilita oscilacao do anel (1 = oscila, 0 = congela estagio 0)
    input  wire rst_n,  // Reset ativo baixo direto na porta NAND3 do estagio 0
    output wire ro_clk  // Saida de clock gerada pelo anel Schmitt 1.8V (~100 MHz nominais)
);
endmodule
