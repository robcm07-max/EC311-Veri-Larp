`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: btn_debounce_pulse
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// One push button  ->  one single-clock pulse per press.
//
// Three stages, in order:
//   1. two-flip-flop synchroniser     -- the button pad is asynchronous to clk,
//                                        so sampling it directly would risk
//                                        metastability inside the design.
//   2. integrating debounce counter   -- the mechanical contact has to hold the
//                                        SAME value for DEBOUNCE_CYCLES clocks
//                                        before we believe it.  Any bounce
//                                        restarts the count.
//   3. rising-edge one-shot           -- asserts "pulse" for exactly one clock
//                                        when the debounced level goes 0 -> 1.
//                                        Holding the button down therefore
//                                        produces exactly one pulse; the next
//                                        pulse needs a release first.
//
// Why this is a new module instead of FSM_Verilog/debouncer.v:
//   debouncer.v has no input synchroniser, a hard-coded 10 ms time, and a
//   33-bit counter.  It is still used by FSM_Verilog/fpga_view.v and is left
//   completely untouched -- this module has a different name so both can
//   coexist in the same Vivado project.
//
// Clock  : system clock (100 MHz on the lab board).  No generated clocks.
// Reset  : synchronous, active high -- same convention as debouncer.v.
//////////////////////////////////////////////////////////////////////////////////

module btn_debounce_pulse #(
    // 1_000_000 clocks = 10 ms at 100 MHz.  Override for simulation.
    parameter DEBOUNCE_CYCLES = 1000000,
    parameter CNT_W           = 20            // must hold DEBOUNCE_CYCLES-1
)(
    input      clk,
    input      rst,          // synchronous, active high
    input      btn_raw,      // asynchronous, active high (board push button)
    output reg level,        // clean, debounced button level
    output reg pulse         // exactly one clk wide on each 0 -> 1 of "level"
    );

    // ---- stage 1: synchroniser -------------------------------------------
    reg sync0, sync1;
    always @(posedge clk) begin
        if (rst) begin
            sync0 <= 1'b0;
            sync1 <= 1'b0;
        end else begin
            sync0 <= btn_raw;
            sync1 <= sync0;
        end
    end

    // ---- stage 2: integrating debounce counter ---------------------------
    reg [CNT_W-1:0] count;
    always @(posedge clk) begin
        if (rst) begin
            count <= {CNT_W{1'b0}};
            level <= 1'b0;
        end else if (sync1 == level) begin
            count <= {CNT_W{1'b0}};                 // agrees: nothing to do
        end else if (count == (DEBOUNCE_CYCLES - 1)) begin
            count <= {CNT_W{1'b0}};
            level <= sync1;                         // held long enough: accept
        end else begin
            count <= count + 1'b1;
        end
    end

    // ---- stage 3: rising-edge one-shot -----------------------------------
    reg level_d;
    always @(posedge clk) begin
        if (rst) begin
            level_d <= 1'b0;
            pulse   <= 1'b0;
        end else begin
            level_d <= level;
            pulse   <= level & ~level_d;
        end
    end

endmodule
