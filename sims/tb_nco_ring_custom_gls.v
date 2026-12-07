// sims/tb_nco_ring_custom_gls.v
// =============================================================================
// Testbench GLS + SDF para `nco_ring_custom` (RUN_2026-12-03_14-01-46)
//   - Netlist pos-P&R: final/nl/nco_ring_custom.nl.v
//   - Back-annotation SDF: nom_tt_025C_1v80 / nom_ss_100C_1v60 / nom_ff_n40C_1v95
//   - Varredura de 24 FTWs (1,00 MHz a 50,00 MHz), FTW=0, troca dinamica,
//     congelamento via en=0->1, reset a quente rst_n=0->1 e medicao de jitter
//     deterministico de quantizacao no pino `nco_out`.
// =============================================================================

`timescale 1ns/1ps

module tb_nco_ring_custom_gls;

    localparam integer BITS      = 24;
    localparam real    TWO_POW_B = 16777216.0; // 2^24

    reg             en;
    reg             rst_n;
    reg  [BITS-1:0] ftw;
    wire            ro_clk;
    wire            nco_out;
    wire [BITS-1:0] phase_out;

    integer n_pass;
    integer n_fail;
    integer k;

    real t_ro_start, t_ro_end, t_ro_meas, f_ro_meas_hz;

    // Instancia do netlist fisico pos-P&R (sem pinos de alimentacao)
    nco_ring_custom dut (
        .en        (en),
        .rst_n     (rst_n),
        .ftw       (ftw),
        .ro_clk    (ro_clk),
        .nco_out   (nco_out),
        .phase_out (phase_out)
    );

    // -------------------------------------------------------------------------
    // Task: mede periodo/frequencia media + jitter pk-pk de `nco_out` para 1 FTW
    // -------------------------------------------------------------------------
    task automatic test_ftw;
        input [159:0] label;
        input real    target_freq_hz;
        input integer cycles_avg;
        real    ftw_real;
        integer ftw_int;
        real    expected_freq_hz;
        real    expected_period_ns;
        real    quant_err_hz;
        real    t_prev, t_now, per_ns;
        real    per_min, per_max, t_first, t_last;
        real    meas_freq_hz, meas_period_ns, freq_err_pct, jitter_pp_ns;
        integer cyc;
        integer saw_x;
        begin
            ftw_real = (target_freq_hz * TWO_POW_B) / f_ro_meas_hz;
            ftw_int  = $rtoi(ftw_real + 0.5);
            if (ftw_int < 1)
                ftw_int = 1;
            if (ftw_int > ((1 << (BITS - 1))))
                ftw_int = (1 << (BITS - 1));

            expected_freq_hz   = (ftw_int * f_ro_meas_hz) / TWO_POW_B;
            expected_period_ns = 1.0e9 / expected_freq_hz;
            quant_err_hz       = target_freq_hz - expected_freq_hz;

            // Aplica FTW na borda de descida de ro_clk (folga maxima de setup/hold)
            @(negedge ro_clk);
            ftw = ftw_int[BITS-1:0];

            // Aguarda 4 bordas de subida para pipeline ftw_reg -> phase_reg estabilizar
            repeat (4) @(posedge ro_clk);

            // Aguarda primeira borda de subida de nco_out com timeout
            saw_x = 0;
            fork
                begin : wait_first
                    @(posedge nco_out);
                    disable wait_first_to;
                end
                begin : wait_first_to
                    #(expected_period_ns * 6.0 + 200.0);
                    saw_x = 1;
                    disable wait_first;
                end
            join

            if (saw_x) begin
                $display("[FAIL] %0s | FTW=0x%06h | Timeout aguardando borda em nco_out", label, ftw_int[BITS-1:0]);
                n_fail = n_fail + 1;
            end else begin
                t_first = $realtime;
                t_prev  = t_first;
                per_min = 1.0e12;
                per_max = 0.0;

                for (cyc = 0; cyc < cycles_avg; cyc = cyc + 1) begin
                    @(posedge nco_out);
                    t_now  = $realtime;
                    per_ns = t_now - t_prev;
                    if (per_ns < per_min) per_min = per_ns;
                    if (per_ns > per_max) per_max = per_ns;
                    if ((^phase_out === 1'bx) || (nco_out === 1'bx))
                        saw_x = 1;
                    t_prev = t_now;
                end
                t_last = t_now;

                meas_period_ns = (t_last - t_first) / cycles_avg;
                meas_freq_hz   = 1.0e9 / meas_period_ns;
                jitter_pp_ns   = per_max - per_min;
                if (expected_freq_hz > 0.0)
                    freq_err_pct = ((meas_freq_hz - expected_freq_hz) / expected_freq_hz) * 100.0;
                else
                    freq_err_pct = 0.0;
                if (freq_err_pct < 0.0)
                    freq_err_pct = -freq_err_pct;

                // Para divisoes nao-inteiras por N, a media em `cycles_avg` converge para f_esperada;
                // toleramos ate max(1.5%, 1*T_ro/cycles_avg) + pequena folga numerica
                if (!saw_x && (freq_err_pct <= 2.5)) begin
                    $display("[PASS] %0s | FTW=0x%06h (%7d) | f_esp=%7.3f MHz | f_med=%7.3f MHz | err=%5.2f%% | T_min/max=%6.2f/%6.2f ns (Jpp=%5.2f ns) | q_err=%+6.2f Hz",
                             label, ftw_int[BITS-1:0], ftw_int,
                             expected_freq_hz / 1.0e6, meas_freq_hz / 1.0e6,
                             freq_err_pct, per_min, per_max, jitter_pp_ns, quant_err_hz);
                    n_pass = n_pass + 1;
                end else begin
                    $display("[FAIL] %0s | FTW=0x%06h (%7d) | f_esp=%7.3f MHz | f_med=%7.3f MHz | err=%5.2f%% | saw_x=%0d",
                             label, ftw_int[BITS-1:0], ftw_int,
                             expected_freq_hz / 1.0e6, meas_freq_hz / 1.0e6,
                             freq_err_pct, saw_x);
                    n_fail = n_fail + 1;
                end
            end
        end
    endtask

    initial begin
        `ifdef VCD_FILE
            $dumpfile(`VCD_FILE);
        `else
            $dumpfile("nco_ring_custom_gls.vcd");
        `endif
        $dumpvars(0, tb_nco_ring_custom_gls);

        `ifdef SDF_FILE
            $sdf_annotate(`SDF_FILE, dut);
        `endif

        n_pass = 0;
        n_fail = 0;
        en     = 1'b0;
        rst_n  = 1'b0;
        ftw    = {BITS{1'b0}};

        #30;
        if (phase_out !== {BITS{1'b0}} || nco_out !== 1'b0) begin
            $display("[FAIL] Reset inicial invalido: phase_out=%h nco_out=%b", phase_out, nco_out);
            n_fail = n_fail + 1;
        end else begin
            $display("[PASS] Reset inicial limpo: phase_out=0x000000 nco_out=0");
            n_pass = n_pass + 1;
        end

        // Libera anel e reset
        en    = 1'b1;
        rst_n = 1'b1;

        // Aguarda estabilizacao do sincronizador de reset (2+ bordas) e mede f_ro real
        repeat (5) @(posedge ro_clk);
        t_ro_start = $realtime;
        repeat (10) @(posedge ro_clk);
        t_ro_end = $realtime;
        t_ro_meas    = (t_ro_end - t_ro_start) / 10.0;
        f_ro_meas_hz = 1.0e9 / t_ro_meas;

        $display("================================================================================");
        $display(" GLS + SDF `nco_ring_custom` | T_ro = %0.3f ns | f_ro = %0.3f MHz",
                 t_ro_meas, f_ro_meas_hz / 1.0e6);
        $display("================================================================================");

        // Varredura de 24 FTWs (1,00 MHz a 50,00 MHz relativo ao f_ro nominal ou medido)
        test_ftw("01)  1.00 MHz",  1_000_000.0 * (f_ro_meas_hz / 1.0e8),  4);
        test_ftw("02)  1.35 MHz",  1_350_000.0 * (f_ro_meas_hz / 1.0e8),  5);
        test_ftw("03)  2.00 MHz",  2_000_000.0 * (f_ro_meas_hz / 1.0e8),  6);
        test_ftw("04)  2.50 MHz",  2_500_000.0 * (f_ro_meas_hz / 1.0e8),  8);
        test_ftw("05)  3.75 MHz",  3_750_000.0 * (f_ro_meas_hz / 1.0e8), 10);
        test_ftw("06)  5.00 MHz",  5_000_000.0 * (f_ro_meas_hz / 1.0e8), 12);
        test_ftw("07)  6.25 MHz",  6_250_000.0 * (f_ro_meas_hz / 1.0e8), 16);
        test_ftw("08)  7.50 MHz",  7_500_000.0 * (f_ro_meas_hz / 1.0e8), 16);
        test_ftw("09) 10.00 MHz", 10_000_000.0 * (f_ro_meas_hz / 1.0e8), 20);
        test_ftw("10) 12.50 MHz", 12_500_000.0 * (f_ro_meas_hz / 1.0e8), 20);
        test_ftw("11) 14.80 MHz", 14_800_000.0 * (f_ro_meas_hz / 1.0e8), 24);
        test_ftw("12) 16.00 MHz", 16_000_000.0 * (f_ro_meas_hz / 1.0e8), 24);
        test_ftw("13) 18.75 MHz", 18_750_000.0 * (f_ro_meas_hz / 1.0e8), 24);
        test_ftw("14) 20.00 MHz", 20_000_000.0 * (f_ro_meas_hz / 1.0e8), 24);
        test_ftw("15) 22.33 MHz", 22_333_333.0 * (f_ro_meas_hz / 1.0e8), 30);
        test_ftw("16) 25.00 MHz", 25_000_000.0 * (f_ro_meas_hz / 1.0e8), 32);
        test_ftw("17) 28.13 MHz", 28_125_000.0 * (f_ro_meas_hz / 1.0e8), 32);
        test_ftw("18) 31.42 MHz", 31_415_926.0 * (f_ro_meas_hz / 1.0e8), 32);
        test_ftw("19) 33.33 MHz", 33_333_333.0 * (f_ro_meas_hz / 1.0e8), 36);
        test_ftw("20) 37.50 MHz", 37_500_000.0 * (f_ro_meas_hz / 1.0e8), 36);
        test_ftw("21) 40.00 MHz", 40_000_000.0 * (f_ro_meas_hz / 1.0e8), 40);
        test_ftw("22) 43.75 MHz", 43_750_000.0 * (f_ro_meas_hz / 1.0e8), 40);
        test_ftw("23) 46.50 MHz", 46_500_000.0 * (f_ro_meas_hz / 1.0e8), 40);
        test_ftw("24) 50.00 MHz", 50_000_000.0 * (f_ro_meas_hz / 1.0e8), 40);

        // Teste de borda: FTW = 1 (passo minimo delta_f = f_ro / 2^24 ~= 5,96 Hz @ 100 MHz)
        // Tambem mede atrasos pos-layout SDF (u_ro_macro.ro_clk -> pino ro_clk e -> phase_out[0])
        @(negedge ro_clk);
        ftw = 24'd1;
        repeat (4) @(posedge ro_clk);
        begin : chk_ftw1_and_sdf
            reg [BITS-1:0] ph_prev;
            integer        step_ok;
            real           t_src, t_ro_pin, t_ph0;
            real           dly_ro_clk, dly_phase0;
            step_ok = 1;
            @(negedge ro_clk);
            ph_prev = phase_out;
            for (k = 0; k < 8; k = k + 1) begin
                @(posedge dut.u_ro_macro.ro_clk);
                t_src = $realtime;
                fork
                    begin : wait_ro_pin
                        @(posedge ro_clk);
                        t_ro_pin = $realtime;
                    end
                    begin : wait_ph0
                        @(phase_out[0]);
                        t_ph0 = $realtime;
                    end
                join
                if (k == 0) begin
                    dly_ro_clk = t_ro_pin - t_src;
                    dly_phase0 = t_ph0 - t_src;
                end
                @(negedge ro_clk);
                if (phase_out !== (ph_prev + 24'd1))
                    step_ok = 0;
                ph_prev = phase_out;
            end
            if (step_ok && dly_ro_clk > 0.0 && dly_phase0 > 0.0) begin
                $display("[PASS] FTW=1 passo minimo validado (8 ciclos +1) | SDF dly: ro_clk=%0.3f ns, phase_out[0]=%0.3f ns",
                         dly_ro_clk, dly_phase0);
                n_pass = n_pass + 1;
            end else begin
                $display("[FAIL] FTW=1 ou atraso SDF invalido (step_ok=%0d, dly_ro=%0.3f, dly_ph0=%0.3f)",
                         step_ok, dly_ro_clk, dly_phase0);
                n_fail = n_fail + 1;
            end
        end

        // Teste de borda: FTW = 0 (acumulador deve congelar no valor atual)
        @(negedge ro_clk);
        ftw = {BITS{1'b0}};
        repeat (4) @(posedge ro_clk);
        begin : chk_ftw0
            reg [BITS-1:0] ph_snap;
            ph_snap = phase_out;
            repeat (10) @(posedge ro_clk);
            if (phase_out === ph_snap) begin
                $display("[PASS] FTW=0 manteve fase estavel em 0x%06h", ph_snap);
                n_pass = n_pass + 1;
            end else begin
                $display("[FAIL] FTW=0 alterou fase de 0x%06h para 0x%06h", ph_snap, phase_out);
                n_fail = n_fail + 1;
            end
        end

        // Teste de congelamento via en=0 e retomada via en=1
        @(negedge ro_clk);
        ftw = 24'h19999A; // ~10 MHz
        repeat (6) @(posedge ro_clk);
        @(negedge ro_clk);
        en = 1'b0;
        #(t_ro_meas * 3.0);
        begin : chk_freeze
            reg [BITS-1:0] ph_frozen;
            integer clk_edges;
            ph_frozen = phase_out;
            clk_edges = 0;
            fork
                begin : count_edges
                    forever begin
                        @(posedge ro_clk or negedge ro_clk);
                        clk_edges = clk_edges + 1;
                    end
                end
                begin : wait_freeze
                    #(t_ro_meas * 6.0);
                    disable count_edges;
                end
            join
            if (clk_edges == 0 && phase_out === ph_frozen) begin
                $display("[PASS] Congelamento en=0 validado (0 bordas em ro_clk, phase=0x%06h)", ph_frozen);
                n_pass = n_pass + 1;
            end else begin
                $display("[FAIL] Falha no congelamento en=0 (clk_edges=%0d)", clk_edges);
                n_fail = n_fail + 1;
            end
        end

        // Retomada apos en=1
        en = 1'b1;
        repeat (6) @(posedge ro_clk);
        if (^phase_out !== 1'bx) begin
            $display("[PASS] Retomada en=1 sem estados X (phase=0x%06h)", phase_out);
            n_pass = n_pass + 1;
        end else begin
            $display("[FAIL] Retomada en=1 apresentou X (phase=%h)", phase_out);
            n_fail = n_fail + 1;
        end

        // Reset a quente em operacao
        #15;
        rst_n = 1'b0;
        #25;
        if (phase_out === {BITS{1'b0}} && nco_out === 1'b0) begin
            $display("[PASS] Reset a quente rst_n=0 limpou phase_out=0x000000");
            n_pass = n_pass + 1;
        end else begin
            $display("[FAIL] Reset a quente falhou: phase_out=%h", phase_out);
            n_fail = n_fail + 1;
        end
        rst_n = 1'b1;
        repeat (10) @(posedge ro_clk);

        $display("================================================================================");
        $display(" RESUMO GLS: PASS=%0d | FAIL=%0d", n_pass, n_fail);
        $display("================================================================================");
        if (n_fail != 0)
            $fatal(1, "GLS falhou com %0d erros", n_fail);
        $finish;
    end

endmodule
