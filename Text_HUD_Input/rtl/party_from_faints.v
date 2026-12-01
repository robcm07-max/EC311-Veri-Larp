`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: party_from_faints
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// ADAPTER, not a game rule.
//
// hud_top wants an "alive" bit mask per team plus the active slot number, the
// way the Phase 4 spec describes (alive_player / alive_enemy).  main_fsm does
// not publish those signals yet -- today it publishes p_faint_count and
// e_faint_count, and it sends creatures out strictly in slot order (slot 0
// first, then slot 1, ...).  Under that rule the mask is implied:
//
//      slots 0 .. faint_count-1   have fainted
//      slot  faint_count          is the one currently out
//      slots above that           are still on the bench
//
// Keeping that translation in its own small module means that the day Person 1
// does publish a real alive_player / alive_enemy vector, this adapter is
// deleted and hud_top is wired straight to the FSM -- nothing inside the HUD
// changes.  main_fsm.v itself was not modified.
//////////////////////////////////////////////////////////////////////////////////

module party_from_faints #(
    parameter SLOTS     = 6,
    parameter TEAM_SIZE = 3            // main_fsm's TEAM_N
)(
    input      [2:0]       faint_count,
    output reg [SLOTS-1:0] alive,
    output     [2:0]       active_slot
    );

    integer i;
    always @(*) begin
        alive = {SLOTS{1'b0}};
        for (i = 0; i < SLOTS; i = i + 1)
            alive[i] = (i < TEAM_SIZE) && (i >= faint_count);
    end

    // the creature currently out is the first one that has not fainted;
    // once the whole team is down there is nobody out, so clamp.
    assign active_slot = (faint_count < TEAM_SIZE) ? faint_count
                                                   : (TEAM_SIZE - 1);

endmodule
