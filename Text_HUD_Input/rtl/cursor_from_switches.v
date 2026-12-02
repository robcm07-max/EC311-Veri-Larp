`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: cursor_from_switches
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Turns main_fsm's move switches into the menu_cursor value the HUD draws the
// arrow from.
//
// Why this exists
// ---------------
// The interface contract lists menu_cursor[1:0] as an FSM-to-display signal,
// but the rules spec v2 says how the slot is actually chosen today:
//
//      "The slot the player has chosen comes from the move switches."
//
// and main_fsm has no menu_cursor output -- it takes selection[3:0] straight
// from SW[3:0] and picks the lowest switch that is on:
//
//      wire [1:0] sel_move = selection[0] ? 2'd0 :
//                            selection[1] ? 2'd1 :
//                            selection[2] ? 2'd2 : 2'd3;
//
// This module is that same priority encoder, so the arrow on screen always
// lands on the move main_fsm would actually use.  It is a copy of one
// expression, NOT a second copy of the menu logic: no state, no decisions.
//
// When no switch is on, main_fsm waits, and there is no chosen slot.  The
// cursor then holds "hold_cursor", which lets the caller decide what to show
// (the demo and menu_nav both pass the last button-driven position, so the
// arrow sits somewhere sensible instead of snapping to slot 3).
//
// Purely combinational.  No clock, no reset.
//////////////////////////////////////////////////////////////////////////////////

module cursor_from_switches(
    input      [3:0] selection,     // main_fsm's selection input (SW[3:0])
    input      [1:0] hold_cursor,   // shown while no switch is on
    output reg [1:0] menu_cursor,   // 0..3, drives the HUD arrow
    output           armed          // high when a switch really is on
    );

    assign armed = |selection;

    always @(*) begin
        if      (selection[0]) menu_cursor = 2'd0;   // lowest switch wins,
        else if (selection[1]) menu_cursor = 2'd1;   // exactly as main_fsm
        else if (selection[2]) menu_cursor = 2'd2;   // resolves sel_move
        else if (selection[3]) menu_cursor = 2'd3;
        else                   menu_cursor = hold_cursor;
    end

endmodule
