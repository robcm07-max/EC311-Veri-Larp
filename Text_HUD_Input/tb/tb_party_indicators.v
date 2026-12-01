`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_party_indicators
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for party_indicators and party_from_faints.
//
// Checks all four visual states, team sizes from 3 to 6, and that the adapter
// that derives the alive mask from main_fsm's faint counters agrees with the
// FSM's "creatures are sent out in slot order" rule.
//////////////////////////////////////////////////////////////////////////////////

module tb_party_indicators;

    localparam [7:0] G_ALIVE  = 8'h11, G_ACTIVE = 8'h12,
                     G_FAINT  = 8'h13, G_EMPTY  = 8'h14;

    reg  [5:0] alive;
    reg  [2:0] active_slot, team_size, slot;
    wire [7:0] ch;

    party_indicators #(.SLOTS(6)) dut (
        .alive(alive), .active_slot(active_slot),
        .team_size(team_size), .slot(slot), .ch(ch));

    reg  [2:0] faint_count;
    wire [5:0] adapt_alive;
    wire [2:0] adapt_active;
    party_from_faints #(.SLOTS(6), .TEAM_SIZE(3)) u_adapt (
        .faint_count(faint_count), .alive(adapt_alive),
        .active_slot(adapt_active));

    integer errors = 0;

    task expect_glyph;
        input integer s;
        input [7:0] want;
        input [8*16-1:0] label;
        begin
            slot = s[2:0];
            #1;
            if (ch !== want) begin
                $display("FAIL: slot %0d gave 0x%02X, expected 0x%02X (%0s)",
                         s, ch, want, label);
                errors = errors + 1;
            end
        end
    endtask

    integer i;

    initial begin
        $display("== tb_party_indicators ==");

        // ---- a fresh 3-creature team, slot 0 out -------------------------
        alive = 6'b000111; active_slot = 3'd0; team_size = 3'd3;
        expect_glyph(0, G_ACTIVE, "out right now");
        expect_glyph(1, G_ALIVE,  "on the bench");
        expect_glyph(2, G_ALIVE,  "on the bench");
        expect_glyph(3, G_EMPTY,  "not in the team");
        expect_glyph(4, G_EMPTY,  "not in the team");
        expect_glyph(5, G_EMPTY,  "not in the team");
        $display("  ok : fresh 3-creature team");

        // ---- after slot 0 faints -----------------------------------------
        alive = 6'b000110; active_slot = 3'd1;
        expect_glyph(0, G_FAINT,  "fainted");
        expect_glyph(1, G_ACTIVE, "out right now");
        expect_glyph(2, G_ALIVE,  "on the bench");
        $display("  ok : a faint changes only that slot");

        // ---- whole team down ---------------------------------------------
        alive = 6'b000000; active_slot = 3'd2;
        expect_glyph(0, G_FAINT, "fainted");
        expect_glyph(1, G_FAINT, "fainted");
        expect_glyph(2, G_FAINT, "fainted");
        $display("  ok : a wiped team shows three crosses");

        // ---- the active slot is only "active" if it is alive -------------
        alive = 6'b000110; active_slot = 3'd0;
        expect_glyph(0, G_FAINT, "fainted beats active");
        $display("  ok : a fainted creature never shows as active");

        // ---- team sizes 3..6 ---------------------------------------------
        for (i = 3; i <= 6; i = i + 1) begin
            team_size   = i[2:0];
            alive       = 6'b111111;
            active_slot = 3'd0;
            begin : size_loop
                integer s;
                for (s = 0; s < 6; s = s + 1) begin
                    slot = s[2:0];
                    #1;
                    if (s >= i) begin
                        if (ch !== G_EMPTY) begin
                            $display("FAIL: team_size %0d slot %0d should be empty", i, s);
                            errors = errors + 1;
                        end
                    end else if (ch === G_EMPTY) begin
                        $display("FAIL: team_size %0d slot %0d should be a real slot", i, s);
                        errors = errors + 1;
                    end
                end
            end
        end
        $display("  ok : team sizes 3 to 6 all show the right number of slots");

        // ---- the faint-count adapter -------------------------------------
        faint_count = 3'd0; #1;
        if (adapt_alive !== 6'b000111 || adapt_active !== 3'd0) begin
            $display("FAIL: faint_count 0 -> alive %b active %0d",
                     adapt_alive, adapt_active);
            errors = errors + 1;
        end
        faint_count = 3'd1; #1;
        if (adapt_alive !== 6'b000110 || adapt_active !== 3'd1) begin
            $display("FAIL: faint_count 1 -> alive %b active %0d",
                     adapt_alive, adapt_active);
            errors = errors + 1;
        end
        faint_count = 3'd2; #1;
        if (adapt_alive !== 6'b000100 || adapt_active !== 3'd2) begin
            $display("FAIL: faint_count 2 -> alive %b active %0d",
                     adapt_alive, adapt_active);
            errors = errors + 1;
        end
        faint_count = 3'd3; #1;
        // whole team down: no live creature, and the slot number stays legal
        if (adapt_alive !== 6'b000000 || adapt_active !== 3'd2) begin
            $display("FAIL: faint_count 3 -> alive %b active %0d",
                     adapt_alive, adapt_active);
            errors = errors + 1;
        end
        $display("  ok : party_from_faints matches main_fsm's slot-order rule");

        if (errors == 0) $display("tb_party_indicators: PASS");
        else             $display("tb_party_indicators: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
