// rtl/nco_ring_custom_1v8/comp_nco_core.v

`timescale 1ns/1ps

`include "nco_params.vh"

// =============================================================================
// Modulo: nco_core
// Descricao:
//   Nucleo digital puramente sincrono do NCO de 24 bits sintetizado em
//   `sky130_fd_sc_hd`. Opera sob o clock interno `ro_clk_int` gerado pela macro.
//   Frequencia de saida: f_nco = (ftw_reg / 2^BITS) * f_clk (faixa 1 a 50 MHz).
// =============================================================================

module nco_core #(
    parameter integer BITS = `NCO_BITS
) (
    input  wire            clk,       // Clock interno bufferizado (ro_clk_int ~100 MHz)
    input  wire            rst_n,     // Reset sincronizado pelo topo (asserto assincrono)
    input  wire [BITS-1:0] ftw,       // Palavra de sintonia (Frequency Tuning Word)
    output wire            nco_out,   // Saida quadrada do NCO (bit MSB do acumulador)
    output wire [BITS-1:0] phase_out  // Palavra completa de fase instantanea do acumulador
);

    // Registradores de 24 bits: totalizam 48 flip-flops de borda de subida
    reg [BITS-1:0] ftw_reg;
    reg [BITS-1:0] phase_reg;

    // Registro sincrono da FTW (continuidade de fase) + soma comportamental mapeada em sky130_fd_sc_hd
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ftw_reg   <= {BITS{1'b0}};
            phase_reg <= {BITS{1'b0}};
        end else begin
            ftw_reg   <= ftw;
            phase_reg <= phase_reg + ftw_reg;
        end
    end

    // Exporta toda a fase e extrai o MSB (alterna na frequencia sintetizada f_nco)
    assign phase_out = phase_reg;
    assign nco_out   = phase_reg[BITS-1];

endmodule
