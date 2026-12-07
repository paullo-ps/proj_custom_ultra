// rtl/nco_ring_custom_1v8/comp_nco_ring_custom.v

`timescale 1ns/1ps
`include "nco_params.vh"

// =============================================================================
// Modulo Top-Level: nco_ring_custom
// Descricao:
//   Integra a hard-macro full-custom 1.8V `ro_custom_macro` ao nucleo digital
//   `nco_core` (sky130_fd_sc_hd). Inclui buffer dedicado de arvore de clock e
//   ponte unica de reset de 2 estagios para inicializacao segura quando o anel para.
// =============================================================================
module nco_ring_custom #(
    parameter integer BITS = `NCO_BITS
) (
    input  wire            en,        // Habilita oscilacao na macro (1 = ativo)
    input  wire            rst_n,     // Reset global ativo em nivel baixo
    input  wire [BITS-1:0] ftw,       // Palavra de sintonia de 24 bits
    output wire            ro_clk,    // Monitoramento externo do clock gerado pelo anel
    output wire            nco_out,   // Clock sintetizado pelo MSB do acumulador NCO
    output wire [BITS-1:0] phase_out  // Barramento de fase de 24 bits do acumulador
);

    wire       ro_clk_macro; // Clock bruto vindo do pino ro_clk da hard-macro
    wire       ro_clk_int;   // Clock bufferizado que dirige os 50 flip-flops + pino de saida
    reg  [1:0] nco_rst_hold; // Sincronizador de 2 FFs para liberar reset de forma sincrona
    wire       nco_rst_n;    // Reset efetivo entregue ao nucleo NCO

    // 1) Hard-macro do Ring Oscillator Schmitt Trigger 1.8V (63 MOSFETs, 237.60 um2)
    ro_custom_macro u_ro_macro (
        .en     (en),
        .rst_n  (rst_n),
        .ro_clk (ro_clk_macro)
    );

    // 2) Buffer dedicado HD de alta drive (`keep` evita otimizacao no Yosys e cria ancora no SDC)
    (* keep = "true" *) sky130_fd_sc_hd__clkbuf_16 u_clk_out_buf (
        .A (ro_clk_macro),
        .X (ro_clk_int)
    );

    // 3) Ponte unica de reset: entra em reset imediatamente via negedge rst_n (mesmo com clock parado)
    //    e so libera `nco_core` apos 2 bordas de subida estaveis de ro_clk_int
    always @(posedge ro_clk_int or negedge rst_n) begin
        if (!rst_n)
            nco_rst_hold <= 2'b00;
        else
            nco_rst_hold <= {nco_rst_hold[0], 1'b1};
    end

    assign nco_rst_n = rst_n & nco_rst_hold[1];
    assign ro_clk    = ro_clk_int;

    // 4) Nucleo NCO de 24 bits em celulas padrao sky130_fd_sc_hd (somador + registradores)
    nco_core #(
        .BITS (BITS)
    ) u_nco_core (
        .clk       (ro_clk_int),
        .rst_n     (nco_rst_n),
        .ftw       (ftw),
        .nco_out   (nco_out),
        .phase_out (phase_out)
    );

endmodule
