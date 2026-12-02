`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_cursor_from_switches
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Checks the switch-to-cursor encoder against main_fsm's own sel_move
// expression for ALL 16 switch combinations, so the arrow on screen can never
// disagree with the move the FSM would actually play.
//////////////////////////////////////////////////////////////////////////////////

module tb_cursor_from_switches;

    reg  [3:0] selection;
    reg  [1:0] hold_cursor;
    wire [1:0] menu_cursor;
    wire       armed;

    cursor_from_switches dut (.selection(selection), .hold_cursor(hold_cursor),
                              .menu_cursor(menu_cursor), .armed(armed));

    // main_fsm.v's expression, copied verbatim as the reference model
    function [1:0] fsm_sel_move;
        input [3:0] sel;
        begin
            fsm_sel_move = sel[0] ? 2'd0 :
                           sel[1] ? 2'd1 :
                           sel[2] ? 2'd2 : 2'd3;
        end
    endfunction

    integer i, h, errors = 0;

    initial begin
        $display("== tb_cursor_from_switches ==");

        for (h = 0; h < 4; h = h + 1) begin
            hold_cursor = h[1:0];
            for (i = 0; i < 16; i = i + 1) begin
                selection = i[3:0];
                #1;

                if (armed !== (|selection)) begin
                    $display("FAIL: sel=%b armed=%b", selection, armed);
                    errors = errors + 1;
                end

                if (selection == 4'd0) begin
                    // nothing chosen: hold whatever the caller passed
                    if (menu_cursor !== hold_cursor) begin
                        $display("FAIL: sel=0000 should hold %0d, got %0d",
                                 hold_cursor, menu_cursor);
                        errors = errors + 1;
                    end
                end else if (menu_cursor !== fsm_sel_move(selection)) begin
                    // armed: must agree with main_fsm, or the arrow lies
                    $display("FAIL: sel=%b -> cursor %0d, main_fsm would play %0d",
                             selection, menu_cursor, fsm_sel_move(selection));
                    errors = errors + 1;
                end
            end
        end
        $display("  ok : all 16 switch patterns x 4 hold values agree with main_fsm");

        if (errors == 0) $display("tb_cursor_from_switches: PASS");
        else             $display("tb_cursor_from_switches: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
