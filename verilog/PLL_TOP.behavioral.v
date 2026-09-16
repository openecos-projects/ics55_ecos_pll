`timescale 1ns/1ps

module PLL_TOP (
    input           EN,
    input           BP,
    input   [7:0]   N,
    input           SELECT,
    input   [1:0]   OD,
    input           REFCLK,

    inout           AVDD,
    inout           AVSS,
    inout           DVDD,
    inout           DVSS,
    inout           DVDD_DRV,
    inout           DVSS_DRV,

    output reg      CKOUT1 = 0,
    output reg      CKOUT2 = 0,
    output reg      CKTST = 0
);

// Frequency variables
real refclk_freq_mhz = 0;
real vco_freq_mhz    = 0;
real ckout_freq_mhz  = 0;
real cktst_freq_mhz  = 0;
real output_divider  = 1;

// Status flags
reg power_ok       = 0;
reg pll_ready      = 0;
reg config_printed = 0;

// Internal clock sources
reg ref_clk_int = 0;
reg pll_clk_int = 0;

// Output clock mux: BP selects REFCLK or PLL output
always @(*) begin
    CKOUT1 = BP ? ref_clk_int : pll_clk_int;
    CKOUT2 = BP ? ref_clk_int : pll_clk_int;
end

// Supply rails
wire avdd_signal;
wire avss_signal;
wire dvdd_signal;
wire dvss_signal;
wire dvdd_drv_signal;
wire dvss_drv_signal;

assign avdd_signal     = AVDD;
assign avss_signal     = AVSS;
assign dvdd_signal     = DVDD;
assign dvss_signal     = DVSS;
assign dvdd_drv_signal = DVDD_DRV;
assign dvss_drv_signal = DVSS_DRV;

// Power detection
always @* begin
    if (avdd_signal === 1'b1 && avss_signal === 1'b0 &&
        dvdd_signal === 1'b1 && dvss_signal === 1'b0 &&
        dvdd_drv_signal === 1'b1 && dvss_drv_signal === 1'b0) begin
        power_ok = 1;
    end else begin
        power_ok = 0;
    end
end

// Measure REFCLK frequency
task automatic measure_refclk_freq;
    realtime t1, t2;
    reg      valid;
    begin
        refclk_freq_mhz = 0;
        valid = (EN && power_ok);

        if (valid) begin
            @(posedge REFCLK);
            if (!(EN && power_ok)) valid = 0;
        end

        if (valid) begin
            t1 = $realtime;
            @(posedge REFCLK);
            if (!(EN && power_ok)) valid = 0;
        end

        if (valid) begin
            t2 = $realtime;
            if (t2 > t1)
                refclk_freq_mhz = 1000.0 / (t2 - t1);
        end
    end
endtask

// Compute PLL frequencies and check configuration validity
task automatic calculate_pll_frequencies;
    begin
        pll_ready = 1;

        if (refclk_freq_mhz < 5.0 || refclk_freq_mhz > 40.0) begin
            $display("[WARNING] REFCLK %.3f MHz out of 5-40MHz range", refclk_freq_mhz);
            pll_ready = 0;
        end

        if (N <= 8'h10) begin
            $display("[WARNING] N=%d should be >16", N);
            pll_ready = 0;
        end

        vco_freq_mhz = refclk_freq_mhz * N * (SELECT ? 2.0 : 1.0);
        if (vco_freq_mhz < 500.0 || vco_freq_mhz > 1200.0) begin
            $display("[WARNING] VCO %.3f MHz out of 500-1200MHz range", vco_freq_mhz);
            pll_ready = 0;
        end

        case (OD)
            2'b00: output_divider = 1.0;
            2'b01: output_divider = 2.0;
            2'b10: output_divider = 4.0;
            2'b11: output_divider = 8.0;
            default: output_divider = 1.0;
        endcase

        ckout_freq_mhz = vco_freq_mhz / output_divider;
        cktst_freq_mhz = vco_freq_mhz / 64.0;

        if (ckout_freq_mhz <= 0) begin
            $display("[WARNING] CKOUT frequency <= 0");
            pll_ready = 0;
        end
        if (cktst_freq_mhz <= 0) begin
            $display("[WARNING] CKTST frequency <= 0");
            pll_ready = 0;
        end
    end
endtask

// Reference clock pass-through source
// Follows REFCLK whenever power is valid, independent of EN
always begin
    ref_clk_int = 0;
    wait(power_ok);
    while (power_ok) begin
        @(posedge REFCLK);
        ref_clk_int = 1;
        @(negedge REFCLK);
        ref_clk_int = 0;
    end
    ref_clk_int = 0;
end

// PLL clock source
always begin
    pll_clk_int = 0;
    wait(EN && power_ok && pll_ready);
    while (EN && power_ok && pll_ready && ckout_freq_mhz > 0) begin
        pll_clk_int = 0;
        #(500.0 / ckout_freq_mhz);
        pll_clk_int = 1;
        #(500.0 / ckout_freq_mhz);
    end
    pll_clk_int = 0;
end

// CKTST test clock
always begin
    CKTST = 0;
    wait(EN && power_ok && pll_ready && cktst_freq_mhz > 0);
    while (EN && power_ok && pll_ready && cktst_freq_mhz > 0) begin
        CKTST = 0;
        #(500.0 / cktst_freq_mhz);
        CKTST = 1;
        #(500.0 / cktst_freq_mhz);
    end
    CKTST = 0;
end

// PLL configuration process
initial begin
    pll_ready      = 0;
    config_printed = 0;
    refclk_freq_mhz = 0;
    vco_freq_mhz    = 0;
    ckout_freq_mhz  = 0;
    cktst_freq_mhz  = 0;
    output_divider  = 1;

    forever begin
        wait(EN && power_ok);

        measure_refclk_freq;

        if (EN && power_ok) begin
            calculate_pll_frequencies;

            if (pll_ready) begin
                if (!config_printed) begin
                    $display("[INFO] PLL Configured");
                    $display("       REFCLK=%.3fMHz, N=%d, SELECT=%d, OD=%b",
                              refclk_freq_mhz, N, SELECT, OD);
                    $display("       VCO=%.3fMHz, CKOUT=%.3fMHz, CKTST=%.3fMHz",
                              vco_freq_mhz, ckout_freq_mhz, cktst_freq_mhz);
                    config_printed = 1;
                end
            end else begin
                $display("[ERROR] Invalid PLL configuration. PLL output disabled.");
            end

            wait(!EN || !power_ok);

            pll_ready      = 0;
            config_printed = 0;
            refclk_freq_mhz = 0;
            vco_freq_mhz    = 0;
            ckout_freq_mhz  = 0;
            cktst_freq_mhz  = 0;
        end
    end
end

// Recalculate PLL when N, SELECT or OD change while enabled
always @(N or SELECT or OD) begin
    if (EN && power_ok && pll_ready) begin
        calculate_pll_frequencies;
        if (pll_ready) begin
            $display("[INFO] PLL reconfig: N=%d, SELECT=%d, OD=%b", N, SELECT, OD);
            $display("       VCO=%.3fMHz, CKOUT=%.3fMHz, CKTST=%.3fMHz",
                      vco_freq_mhz, ckout_freq_mhz, cktst_freq_mhz);
        end else begin
            $display("[ERROR] Invalid PLL reconfiguration.");
        end
    end
end

initial begin
    $display("[INFO] PLL_TOP Behavioral Model Initialized");
end

endmodule