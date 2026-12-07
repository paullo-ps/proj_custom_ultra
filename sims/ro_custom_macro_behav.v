// sims/ro_custom_macro_behav.v
// =============================================================================
// Stub comportamental para simulacao Gate-Level (GLS + SDF) da hard-macro
// full-custom `ro_custom_macro` (13.50 x 17.60 um = 237.60 um2).
//
// Parametrizacao do periodo do anel:
//   - Padrao: 10.000 ns (100.00 MHz nominais) ou macro `RO_PERIOD_NS`
//   - Pode ser sobrescrito em runtime via plusarg `+RO_PERIOD_NS=<ns>`
//     (por exemplo, usando a frequencia exata extraida por PEX no ngspice).
// =============================================================================

`timescale 1ns/1ps

`ifndef RO_PERIOD_NS
  `define RO_PERIOD_NS 10.0
`endif

module ro_custom_macro (
    input  wire en,
    input  wire rst_n,
    output wire ro_clk
);

    real period_ns;
    real half_period_ns;
    reg  ro_clk_reg;

    initial begin
        period_ns = `RO_PERIOD_NS;
        if ($value$plusargs("RO_PERIOD_NS=%f", period_ns)) begin
            if (period_ns <= 0.0)
                period_ns = `RO_PERIOD_NS;
        end
        half_period_ns = period_ns / 2.0;
        ro_clk_reg = 1'b0;
    end

    // Oscila somente com en=1 e rst_n=1; congela em nivel baixo quando desabilitado/resetado
    always begin
        wait (en === 1'b1 && rst_n === 1'b1);
        #(half_period_ns);
        if (en === 1'b1 && rst_n === 1'b1)
            ro_clk_reg = ~ro_clk_reg;
        else
            ro_clk_reg = 1'b0;
    end

    always @(en or rst_n) begin
        if (en !== 1'b1 || rst_n !== 1'b1)
            ro_clk_reg = 1'b0;
    end

    assign ro_clk = ro_clk_reg;

endmodule
