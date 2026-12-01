`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_button_input
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for button_input / btn_debounce_pulse.
//
// Covered: reset, a clean press, a bouncing press, a long press, release and
// re-press, a glitch shorter than the debounce time, and all four buttons
// pressed at the same time.
//
// DEBOUNCE_CYCLES is overridden to 10 so the simulation stays short; the
// production value is 1_000_000 (10 ms at 100 MHz).
//////////////////////////////////////////////////////////////////////////////////

module tb_button_input;

    localparam DB = 10;          // debounce cycles used in this test

    reg clk = 1'b0;
    reg rst = 1'b1;
    reg up_raw = 0, down_raw = 0, sel_raw = 0, back_raw = 0;

    wire btn_up, btn_down, btn_select, btn_back;
    wire up_lvl, down_lvl, sel_lvl, back_lvl;

    button_input #(.DEBOUNCE_CYCLES(DB), .CNT_W(4)) dut (
        .clk(clk), .rst(rst),
        .btn_up_raw(up_raw), .btn_down_raw(down_raw),
        .btn_select_raw(sel_raw), .btn_back_raw(back_raw),
        .btn_up(btn_up), .btn_down(btn_down),
        .btn_select(btn_select), .btn_back(btn_back),
        .btn_up_level(up_lvl), .btn_down_level(down_lvl),
        .btn_select_level(sel_lvl), .btn_back_level(back_lvl));

    always #5 clk = ~clk;

    // ---- pulse counters and a width checker ------------------------------
    integer n_up = 0, n_down = 0, n_sel = 0, n_back = 0;
    integer errors = 0;
    integer up_run = 0;          // how many clocks btn_up has been high

    always @(posedge clk) begin
        if (btn_up)   n_up   = n_up   + 1;
        if (btn_down) n_down = n_down + 1;
        if (btn_select) n_sel = n_sel + 1;
        if (btn_back) n_back = n_back + 1;

        // a pulse must never be wider than one clock
        if (btn_up) up_run = up_run + 1; else up_run = 0;
        if (up_run > 1) begin
            $display("FAIL: btn_up stayed high for %0d clocks (must be 1)", up_run);
            errors = errors + 1;
        end
    end

    task check;
        input [255:0] name;
        input integer got;
        input integer want;
        begin
            if (got !== want) begin
                $display("FAIL: %0s -- got %0d pulses, expected %0d",
                         name, got, want);
                errors = errors + 1;
            end else begin
                $display("  ok : %0s (%0d pulses)", name, got);
            end
        end
    endtask

    // bounce for "n" clocks, then settle to "final_val"
    task bounce;
        input integer n;
        input final_val;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) begin
                up_raw = k[0];          // toggle every clock
                @(posedge clk);
            end
            up_raw = final_val;
        end
    endtask

    task hold_clks;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) @(posedge clk);
        end
    endtask

    initial begin
        $display("== tb_button_input ==");

        // ---- 1. reset ----------------------------------------------------
        rst = 1'b1;
        hold_clks(5);
        rst = 1'b0;
        hold_clks(5);
        check("reset produces no pulses", n_up + n_down + n_sel + n_back, 0);

        // ---- 2. clean press ----------------------------------------------
        up_raw = 1'b1;
        hold_clks(DB + 10);
        up_raw = 1'b0;
        hold_clks(DB + 10);
        check("clean press", n_up, 1);

        // ---- 3. bouncing press -------------------------------------------
        n_up = 0;
        bounce(14, 1'b1);                 // 14 clocks of contact chatter
        hold_clks(DB + 10);               // then held steady high
        up_raw = 1'b0;
        hold_clks(DB + 10);
        check("bouncing press -> single pulse", n_up, 1);

        // ---- 4. long press -----------------------------------------------
        n_up = 0;
        up_raw = 1'b1;
        hold_clks(500);                   // held down a long time
        check("long press -> no repeat", n_up, 1);

        // ---- 5. release and press again ----------------------------------
        up_raw = 1'b0;
        hold_clks(DB + 10);
        up_raw = 1'b1;
        hold_clks(DB + 10);
        check("re-press after release", n_up, 2);
        up_raw = 1'b0;
        hold_clks(DB + 10);

        // ---- 6. glitch shorter than the debounce time --------------------
        n_up = 0;
        up_raw = 1'b1;
        hold_clks(DB - 4);                // too short to be believed
        up_raw = 1'b0;
        hold_clks(DB + 10);
        check("short glitch rejected", n_up, 0);

        // ---- 7. all four at once -----------------------------------------
        n_up = 0; n_down = 0; n_sel = 0; n_back = 0;
        up_raw = 1; down_raw = 1; sel_raw = 1; back_raw = 1;
        hold_clks(DB + 10);
        up_raw = 0; down_raw = 0; sel_raw = 0; back_raw = 0;
        hold_clks(DB + 10);
        check("simultaneous: up",     n_up,   1);
        check("simultaneous: down",   n_down, 1);
        check("simultaneous: select", n_sel,  1);
        check("simultaneous: back",   n_back, 1);

        // ---- 8. reset while held cancels the press -----------------------
        n_up = 0;
        up_raw = 1'b1;
        hold_clks(3);
        rst = 1'b1;
        hold_clks(3);
        rst = 1'b0;
        hold_clks(DB + 10);
        // after reset the level restarts at 0, so the still-held button is
        // seen as a fresh press: exactly one pulse, never zero or two.
        check("reset mid-press -> one clean pulse", n_up, 1);

        if (errors == 0) $display("tb_button_input: PASS");
        else             $display("tb_button_input: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
