`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: party_indicators
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// The little row of dots that shows how much of a team is still standing.
//
// It is a pure character lookup: given a slot number it returns the glyph that
// slot should show, and hud_composer writes that glyph into the text buffer.
// Doing it as characters instead of as its own pixel shape means it costs
// nothing in the per-pixel path and automatically inherits the text colour.
//
// Four visually distinct states, using the HUD glyphs added to font_rom:
//      0x11  solid disc    creature is alive
//      0x12  hollow ring   creature is alive AND is the one currently out
//      0x13  cross         creature has fainted
//      0x14  small dash    slot is not part of this team (team_size < SLOTS)
//
// Bit i of "alive" is slot i.  The project runs TEAM_N = 3 (see main_fsm.v)
// but the rules allow three to six, so SLOTS defaults to 6 and team_size says
// how many of them are real.
//////////////////////////////////////////////////////////////////////////////////

module party_indicators #(
    parameter SLOTS = 6
)(
    input      [SLOTS-1:0] alive,        // 1 = that creature still has HP
    input      [2:0]       active_slot,  // which one is currently out
    input      [2:0]       team_size,    // 3 .. SLOTS
    input      [2:0]       slot,         // which indicator we are asking about
    output reg [7:0]       ch            // glyph to draw
    );

    localparam [7:0] GLYPH_ALIVE  = 8'h11,
                     GLYPH_ACTIVE = 8'h12,
                     GLYPH_FAINT  = 8'h13,
                     GLYPH_EMPTY  = 8'h14;

    reg slot_alive;

    always @(*) begin
        slot_alive = (slot < SLOTS) ? alive[slot[2:0]] : 1'b0;

        if (slot >= team_size)            ch = GLYPH_EMPTY;   // unused slot
        else if (!slot_alive)             ch = GLYPH_FAINT;   // fainted
        else if (slot == active_slot)     ch = GLYPH_ACTIVE;  // out right now
        else                              ch = GLYPH_ALIVE;   // on the bench
    end

endmodule
