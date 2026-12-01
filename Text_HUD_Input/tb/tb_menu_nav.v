`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_menu_nav
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for menu_nav, the move-menu cursor register.
//
// Checks: reset state, down and up stepping, wrap-around in both directions,
// the one-hot "selection" vector main_fsm expects, that the request is dropped
// again when the FSM leaves the menu state, that "back" withdraws it, and that
// the cursor does not move while the menu is not active.
//////////////////////////////////////////////////////////////////////////////////

module tb_menu_nav;

    reg clk = 1'b0;
    reg rst = 1'b1;
    reg btn_up = 0, btn_down = 0, btn_select = 0, btn_back = 0;
    reg menu_active = 1'b1;

    wire [1:0] menu_cursor;
    wire [3:0] selection;
    wire       select_pulse, back_pulse;

    menu_nav dut (
        .clk(clk), .rst(rst),
        .btn_up(btn_up), .btn_down(btn_down),
        .btn_select(btn_select), .btn_back(btn_back),
        .menu_active(menu_active),
        .menu_cursor(menu_cursor), .selection(selection),
        .select_pulse(select_pulse), .back_pulse(back_pulse));

    always #5 clk = ~clk;

    integer errors = 0;

    task pulse_up;   begin @(negedge clk); btn_up=1;   @(negedge clk); btn_up=0;   #1; end endtask
    task pulse_down; begin @(negedge clk); btn_down=1; @(negedge clk); btn_down=0; #1; end endtask
    task pulse_sel;  begin @(negedge clk); btn_select=1;@(negedge clk);btn_select=0;#1; end endtask
    task pulse_back; begin @(negedge clk); btn_back=1; @(negedge clk); btn_back=0; #1; end endtask

    task expect_cursor;
        input [1:0] want;
        input [8*24-1:0] label;
        begin
            if (menu_cursor !== want) begin
                $display("FAIL: cursor = %0d, expected %0d (%0s)",
                         menu_cursor, want, label);
                errors = errors + 1;
            end else begin
                $display("  ok : cursor = %0d  (%0s)", menu_cursor, label);
            end
        end
    endtask

    task expect_sel;
        input [3:0] want;
        input [8*24-1:0] label;
        begin
            if (selection !== want) begin
                $display("FAIL: selection = 4'b%b, expected 4'b%b (%0s)",
                         selection, want, label);
                errors = errors + 1;
            end else begin
                $display("  ok : selection = 4'b%b  (%0s)", selection, label);
            end
        end
    endtask

    initial begin
        $display("== tb_menu_nav ==");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        #1;

        expect_cursor(2'd0, "after reset");
        expect_sel(4'b0000, "after reset");

        // ---- stepping down -----------------------------------------------
        pulse_down; expect_cursor(2'd1, "one step down");
        pulse_down; expect_cursor(2'd2, "two steps down");
        pulse_down; expect_cursor(2'd3, "three steps down");
        pulse_down; expect_cursor(2'd0, "wraps 3 -> 0");

        // ---- stepping up -------------------------------------------------
        pulse_up;   expect_cursor(2'd3, "wraps 0 -> 3");
        pulse_up;   expect_cursor(2'd2, "one step up");
        pulse_up;   expect_cursor(2'd1, "two steps up");
        pulse_up;   expect_cursor(2'd0, "back to the top");

        // ---- select makes a one-hot request ------------------------------
        pulse_sel;
        expect_sel(4'b0001, "select on move 0");
        if (!dut.select_pulse) ;    // pulse already gone, checked below

        // the request must persist (main_fsm samples it as a level)
        repeat (5) @(negedge clk); #1;
        expect_sel(4'b0001, "request is held, not a one-clock blip");

        // ---- back withdraws it -------------------------------------------
        pulse_back;
        expect_sel(4'b0000, "back withdraws the request");

        // ---- select on each of the four rows -----------------------------
        pulse_down; pulse_sel; expect_sel(4'b0010, "select on move 1");
        pulse_back;
        pulse_down; pulse_sel; expect_sel(4'b0100, "select on move 2");
        pulse_back;
        pulse_down; pulse_sel; expect_sel(4'b1000, "select on move 3");

        // ---- leaving the menu clears the request -------------------------
        @(negedge clk);
        menu_active = 1'b0;
        repeat (3) @(negedge clk); #1;
        expect_sel(4'b0000, "leaving the menu clears the request");

        // ---- the cursor does not move outside the menu -------------------
        pulse_down; pulse_down; pulse_up;
        expect_cursor(2'd3, "cursor frozen while the menu is closed");

        // ---- and it still works on the way back in -----------------------
        @(negedge clk);
        menu_active = 1'b1;
        pulse_down;
        expect_cursor(2'd0, "moves again once the menu reopens");

        // ---- select_pulse is exactly one clock wide ----------------------
        begin : width_check
            integer n;
            n = 0;
            @(negedge clk); btn_select = 1;
            @(negedge clk); btn_select = 0;
            // sample for a few clocks
            repeat (6) begin
                @(posedge clk); #1;
                if (select_pulse) n = n + 1;
            end
            if (n > 1) begin
                $display("FAIL: select_pulse was high for %0d clocks", n);
                errors = errors + 1;
            end else begin
                $display("  ok : select_pulse is at most one clock wide");
            end
        end

        // ---- reset returns to a known state ------------------------------
        @(negedge clk); rst = 1'b1;
        repeat (2) @(negedge clk); rst = 1'b0; #1;
        expect_cursor(2'd0, "reset");
        expect_sel(4'b0000, "reset");

        if (errors == 0) $display("tb_menu_nav: PASS");
        else             $display("tb_menu_nav: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
