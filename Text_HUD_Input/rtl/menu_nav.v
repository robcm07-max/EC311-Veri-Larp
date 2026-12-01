`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: menu_nav
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Cursor register for the four-move battle menu.
//
// This is deliberately NOT a battle state machine -- main_fsm (Person 1) still
// owns every game decision.  All this block does is remember which of the four
// menu rows the player is pointing at, which is the "menu_cursor" value the
// HUD needs in order to draw the arrow.
//
// It also exposes the cursor as the one-hot "selection[3:0]" vector that
// main_fsm already expects on its "selection" input, so the buttons can replace
// the four slide switches without touching main_fsm:
//
//      selection is 4'b0000 while no move is armed, and becomes one-hot as soon
//      as btn_select is pressed in the menu state.  main_fsm leaves
//      MOVE_SELECTION when "selection != 0", latches sel_move, and we clear
//      selection again as soon as the FSM is no longer in the menu state.
//
// Clock  : system clock.      Reset: synchronous, active high.
//////////////////////////////////////////////////////////////////////////////////

module menu_nav(
    input            clk,
    input            rst,

    input            btn_up,        // one-clock pulses from button_input
    input            btn_down,
    input            btn_select,
    input            btn_back,

    input            menu_active,   // high while the FSM is in MOVE_SELECTION
                                    // (game_state == 3'd1)

    output reg [1:0] menu_cursor,   // 0..3, which move row the arrow is on
    output reg [3:0] selection,     // one-hot move request for main_fsm
    output reg       select_pulse,  // one clock, cursor confirmed
    output reg       back_pulse     // one clock, player pressed back
    );

    always @(posedge clk) begin
        if (rst) begin
            menu_cursor  <= 2'd0;
            selection    <= 4'b0000;
            select_pulse <= 1'b0;
            back_pulse   <= 1'b0;
        end else begin
            select_pulse <= 1'b0;
            back_pulse   <= 1'b0;

            if (!menu_active) begin
                // Outside the menu the request is withdrawn so that main_fsm
                // sees selection == 0 the next time it reaches MOVE_SELECTION.
                selection <= 4'b0000;
            end else begin
                if (btn_up)
                    menu_cursor <= menu_cursor - 2'd1;   // wraps 0 -> 3
                else if (btn_down)
                    menu_cursor <= menu_cursor + 2'd1;   // wraps 3 -> 0

                if (btn_select) begin
                    selection    <= 4'b0001 << menu_cursor;
                    select_pulse <= 1'b1;
                end else if (btn_back) begin
                    selection    <= 4'b0000;
                    back_pulse   <= 1'b1;
                end
            end
        end
    end

endmodule
