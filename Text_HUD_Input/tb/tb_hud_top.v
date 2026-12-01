`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_hud_top
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for the complete HUD.
//
// It drives hud_top with battle states that main_fsm can actually produce,
// waits for the composer to finish a repaint, then inspects the character
// screen and the pixel output.  It also PRINTS the character screen, so the
// whole HUD can be eyeballed in the simulation log without a monitor.
//
// Checks:
//   * creature names, HP numbers and party dots land in the right cells
//   * the cursor arrow follows menu_cursor for all four positions
//   * the four move names shown are the ones belonging to the active creature,
//     and they change when the active creature changes
//   * every message id 0..20 renders, inside the message box, with the
//     creature and move names substituted
//   * unknown message ids fall back safely
//   * layer priority: text beats the HP bar, the HP bar beats the panel plate
//   * nothing is drawn outside the 320x240 logical screen
//////////////////////////////////////////////////////////////////////////////////

module tb_hud_top;

    localparam COLS = 40, ROWS = 30;
    // layout constants, must match hud_top's defaults
    localparam EP_C = 1,  EP_R = 1,  PP_C = 17, PP_R = 16;
    localparam NAME_DC = 2, PARTY_DC = 13, HPN_DC = 2;
    localparam MSG_R = 23, MSG_TEXT_R = 24, MSG_LINES = 5;
    localparam MENU_C = 20, MENU_R = 23, MENU_ROW0 = 24;
    localparam MENU_CUR_C = MENU_C + 1, MENU_NAME_C = MENU_C + 3;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #5 clk = ~clk;

    reg [2:0] p_id = 3'd0, e_id = 3'd2;
    reg [7:0] p_hp = 8'd200, p_hp_max = 8'd200;
    reg [7:0] e_hp = 8'd244, e_hp_max = 8'd244;
    reg [5:0] msg_id = 6'd4;
    reg [2:0] arg_a = 3'd0;
    reg [4:0] arg_b = 5'd1;
    reg [2:0] game_state = 3'd1;
    reg [1:0] menu_cursor = 2'd0;
    reg [5:0] alive_player = 6'b000111, alive_enemy = 6'b000111;
    reg [2:0] active_player = 3'd0, active_enemy = 3'd0;
    reg [2:0] team_size = 3'd3;

    reg        frame_start = 1'b0;
    reg  [8:0] x = 0, y = 0;
    wire [11:0] hud_rgb;
    wire        hud_on;
    wire [8:0]  hud_x, hud_y;
    wire        hud_busy;

    hud_top dut (
        .clk(clk), .rst(rst), .frame_start(frame_start),
        .p_id(p_id), .e_id(e_id),
        .p_hp(p_hp), .p_hp_max(p_hp_max),
        .e_hp(e_hp), .e_hp_max(e_hp_max),
        .msg_id(msg_id), .arg_a(arg_a), .arg_b(arg_b),
        .game_state(game_state), .menu_cursor(menu_cursor),
        .alive_player(alive_player), .alive_enemy(alive_enemy),
        .active_player(active_player), .active_enemy(active_enemy),
        .team_size(team_size),
        .x(x), .y(y),
        .hud_rgb(hud_rgb), .hud_on(hud_on), .hud_x(hud_x), .hud_y(hud_y),
        .hud_busy(hud_busy));

    integer errors = 0;

    // ---- read one character cell out of the character RAM ----------------
    function [7:0] cell_at;
        input integer r, c;
        begin
            cell_at = dut.u_buffer.mem[r * COLS + c];
        end
    endfunction

    // ---- run exactly one repaint, the way a real frame would -------------
    // This is also a check in itself: if the painter ever failed to finish a
    // pass, the wait below would hang instead of quietly reading a half-drawn
    // screen.
    task repaint;
        integer guard;
        begin
            @(negedge clk);
            frame_start = 1'b1;              // start of vertical blanking
            @(negedge clk);
            frame_start = 1'b0;
            // the pass must start and then finish
            guard = 0;
            while (!hud_busy && guard < 10) begin
                @(posedge clk);
                guard = guard + 1;
            end
            if (!hud_busy) begin
                $display("FAIL: frame_start did not start a repaint");
                errors = errors + 1;
            end
            guard = 0;
            while (hud_busy && guard < 20000) begin
                @(posedge clk);
                guard = guard + 1;
            end
            if (hud_busy) begin
                $display("FAIL: repaint never finished (%0d clocks)", guard);
                errors = errors + 1;
            end
            #1;
        end
    endtask

    // ---- check that a run of cells spells out an expected string ---------
    task expect_text;
        input integer r, c0, n;
        input [8*20-1:0] want;
        integer k;
        reg [7:0] got_ch, want_ch;
        reg bad;
        begin
            bad = 1'b0;
            for (k = 0; k < n; k = k + 1) begin
                got_ch  = cell_at(r, c0 + k);
                want_ch = want[(n-1-k)*8 +: 8];
                if (got_ch !== want_ch) bad = 1'b1;
            end
            if (bad) begin
                $write("FAIL: row %0d col %0d expected \"%0s\", got \"",
                       r, c0, want);
                for (k = 0; k < n; k = k + 1) $write("%0s", cell_at(r, c0 + k));
                $write("\"\n");
                errors = errors + 1;
            end else begin
                $display("  ok : row %2d col %2d = \"%0s\"", r, c0, want);
            end
        end
    endtask

    task expect_cell;
        input integer r, c;
        input [7:0] want;
        input [8*20-1:0] label;
        begin
            if (cell_at(r, c) !== want) begin
                $display("FAIL: cell (%0d,%0d) = 0x%02X, expected 0x%02X (%0s)",
                         r, c, cell_at(r, c), want, label);
                errors = errors + 1;
            end
        end
    endtask

    // ---- print the character screen --------------------------------------
    task dump_screen;
        input [8*40-1:0] title;
        integer r, c;
        reg [7:0] ch;
        begin
            $display("");
            $display("  +----------------------------------------+  %0s", title);
            for (r = 0; r < ROWS; r = r + 1) begin
                $write("  |");
                for (c = 0; c < COLS; c = c + 1) begin
                    ch = cell_at(r, c);
                    // render the box-drawing / dot glyphs as printable stand-ins
                    case (ch)
                        8'h18:   $write("-");
                        8'h19:   $write("|");
                        8'h1A:   $write("+");
                        8'h1B:   $write("+");
                        8'h1C:   $write("+");
                        8'h1D:   $write("+");
                        8'h10:   $write(">");
                        8'h11:   $write("O");
                        8'h12:   $write("o");
                        8'h13:   $write("x");
                        8'h14:   $write("_");
                        default: $write("%0s", ch);
                    endcase
                end
                $write("|\n");
            end
            $display("  +----------------------------------------+");
            $display("");
        end
    endtask

    // ---- is the message box text area blank outside the first line? ------
    task check_msg_inside_box;
        integer r, c;
        begin
            // the frame rows of the message box must still be frame glyphs,
            // i.e. the message never spills out of its box
            for (c = 1; c < 19; c = c + 1) begin
                if (cell_at(MSG_R, c) !== 8'h18) begin
                    $display("FAIL: message spilled onto the box top at col %0d", c);
                    errors = errors + 1;
                end
            end
            for (r = MSG_TEXT_R; r < MSG_TEXT_R + MSG_LINES; r = r + 1) begin
                if (cell_at(r, 0) !== 8'h19) begin
                    $display("FAIL: message spilled onto the left border, row %0d", r);
                    errors = errors + 1;
                end
            end
        end
    endtask

    integer i, k, px, py, lit;
    reg [7:0] c0, c1;
    reg found;

    initial begin
        $display("== tb_hud_top ==");
        repeat (4) @(posedge clk);
        rst = 1'b0;

        // =================================================================
        // 1. menu state: Gengar (player) vs Snorlax (enemy)
        // =================================================================
        p_id = 3'd0; e_id = 3'd2;              // Gengar / Snorlax
        p_hp = 8'd200; p_hp_max = 8'd200;
        e_hp = 8'd244; e_hp_max = 8'd244;
        game_state = 3'd1;                     // MOVE_SELECTION
        msg_id = 6'd4; arg_a = 3'd0;           // MSG_MENU_PROMPT
        menu_cursor = 2'd0;
        repaint;
        dump_screen("menu state, full HP");

        expect_text(EP_R + 1, EP_C + NAME_DC, 7, "Snorlax");
        expect_text(PP_R + 1, PP_C + NAME_DC, 6, "Gengar");
        expect_text(EP_R + 3, EP_C + HPN_DC, 7, "244/244");
        expect_text(PP_R + 3, PP_C + HPN_DC, 7, "200/200");
        expect_text(EP_R + 2, EP_C + 2, 2, "HP");
        expect_text(PP_R + 2, PP_C + 2, 2, "HP");

        // Gengar's four moves, from csv_stuff/moves.csv ids 0..3
        expect_text(MENU_ROW0 + 0, MENU_NAME_C, 4,  "Lick");
        expect_text(MENU_ROW0 + 1, MENU_NAME_C, 11, "Shadow Ball");
        expect_text(MENU_ROW0 + 2, MENU_NAME_C, 11, "Dream Eater");
        expect_text(MENU_ROW0 + 3, MENU_NAME_C, 10, "Nasty Plot");

        // the menu prompt, with the creature name substituted.  In the menu
        // state the message box is only 18 characters wide, so " do?" does not
        // fit after "What will Gengar" and wraps onto the second line -- this
        // is the deterministic token-boundary wrap working.
        expect_text(MSG_TEXT_R,     1, 16, "What will Gengar");
        expect_text(MSG_TEXT_R + 1, 1,  3, "do?");

        // party dots: slot 0 is out (ring), 1 and 2 alive (disc),
        // 3..5 are not part of a 3-creature team (dash)
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 0, 8'h12, "player slot 0 active");
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 1, 8'h11, "player slot 1 alive");
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 2, 8'h11, "player slot 2 alive");
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 3, 8'h14, "player slot 3 unused");
        $display("  ok : party dots show active / alive / unused");

        // =================================================================
        // 2. all four cursor positions
        // =================================================================
        for (i = 0; i < 4; i = i + 1) begin
            menu_cursor = i[1:0];
            repaint;
            for (k = 0; k < 4; k = k + 1) begin
                if (k == i) begin
                    if (cell_at(MENU_ROW0 + k, MENU_CUR_C) !== 8'h10) begin
                        $display("FAIL: cursor %0d: no arrow on row %0d", i, k);
                        errors = errors + 1;
                    end
                end else begin
                    if (cell_at(MENU_ROW0 + k, MENU_CUR_C) !== 8'h20) begin
                        $display("FAIL: cursor %0d: stray arrow on row %0d", i, k);
                        errors = errors + 1;
                    end
                end
            end
        end
        $display("  ok : the arrow follows menu_cursor through all 4 positions");
        menu_cursor = 2'd1;
        repaint;
        dump_screen("cursor on move 2");

        // =================================================================
        // 3. the move names follow the active creature
        // =================================================================
        p_id = 3'd3;                          // Pikachu, moves 12..15
        repaint;
        expect_text(PP_R + 1, PP_C + NAME_DC, 7, "Pikachu");
        expect_text(MENU_ROW0 + 0, MENU_NAME_C, 12, "Quick Attack");
        expect_text(MENU_ROW0 + 1, MENU_NAME_C, 11, "Thunderbolt");
        expect_text(MENU_ROW0 + 2, MENU_NAME_C, 7,  "Thunder");
        expect_text(MENU_ROW0 + 3, MENU_NAME_C, 7,  "Work Up");

        p_id = 3'd5;                          // Caterpie, moves 20..23
        repaint;
        expect_text(MENU_ROW0 + 1, MENU_NAME_C, 8, "Bug Bite");
        expect_text(MENU_ROW0 + 2, MENU_NAME_C, 12, "Struggle Bug");
        $display("  ok : move names change with the active creature");

        // the longest move name must not reach the menu box border
        if (cell_at(MENU_ROW0 + 2, 39) !== 8'h19) begin
            $display("FAIL: a move name overran the menu box border");
            errors = errors + 1;
        end

        // =================================================================
        // 4. HP values and bar colours
        // =================================================================
        p_id = 3'd0; e_id = 3'd2;
        p_hp = 8'd23; p_hp_max = 8'd40;
        e_hp = 8'd0;  e_hp_max = 8'd244;
        repaint;
        expect_text(PP_R + 3, PP_C + HPN_DC, 5, "23/40");
        expect_text(EP_R + 3, EP_C + HPN_DC, 5, "0/244");
        // "0/244" is 5 chars; cells 5 and 6 of the field must be blanked so
        // the longer previous value cannot leave digits behind
        expect_cell(EP_R + 3, EP_C + HPN_DC + 5, 8'h20, "stale digit cleared");
        expect_cell(EP_R + 3, EP_C + HPN_DC + 6, 8'h20, "stale digit cleared");
        $display("  ok : HP numbers update and stale digits are erased");

        // =================================================================
        // 5. every message id, in the non-menu (full width) message box
        // =================================================================
        game_state = 3'd2;                     // message state
        arg_a = 3'd0;                           // Gengar
        arg_b = 5'd1;                           // Shadow Ball
        $display("");
        $display("  --- every msg_id, as rendered (arg_a=Gengar, arg_b=Shadow Ball) ---");
        for (i = 0; i <= 20; i = i + 1) begin
            msg_id = i[5:0];
            repaint;
            $write("   msg %2d : ", i);
            for (k = 0; k < MSG_LINES; k = k + 1) begin
                found = 1'b0;
                for (px = 1; px < 39; px = px + 1)
                    if (cell_at(MSG_TEXT_R + k, px) !== 8'h20) found = 1'b1;
                if (found) begin
                    if (k > 0) $write(" / ");
                    for (px = 1; px < 39; px = px + 1)
                        $write("%0s", cell_at(MSG_TEXT_R + k, px));
                end
            end
            $write("\n");

            // message 0 is deliberately blank; everything else must say
            // something, and nothing may escape the box
            found = 1'b0;
            for (px = 1; px < 39; px = px + 1)
                if (cell_at(MSG_TEXT_R, px) !== 8'h20) found = 1'b1;
            if (i == 0) begin
                if (found) begin
                    $display("FAIL: MSG_NONE should render nothing");
                    errors = errors + 1;
                end
            end else if (!found) begin
                $display("FAIL: msg_id %0d rendered nothing", i);
                errors = errors + 1;
            end
            check_msg_inside_box;
        end
        $display("  ok : msg_id 0..20 all render safely inside the box");

        // exact wording check on the two messages that carry both arguments
        msg_id = 6'd5; arg_a = 3'd0; arg_b = 5'd1;     // MSG_PLAYER_USED
        repaint;
        expect_text(MSG_TEXT_R, 1, 18, "Gengar used Shadow");
        dump_screen("MSG_PLAYER_USED: Gengar used Shadow Ball!");

        msg_id = 6'd6; arg_a = 3'd4; arg_b = 5'd18;    // MSG_ENEMY_USED
        repaint;
        expect_text(MSG_TEXT_R, 1, 15, "Enemy Wobbuffet");
        $display("  ok : creature and move names are substituted dynamically");

        // unknown message ids are safe
        msg_id = 6'd63;
        repaint;
        expect_text(MSG_TEXT_R, 1, 3, "...");
        msg_id = 6'd40;
        repaint;
        expect_text(MSG_TEXT_R, 1, 3, "...");
        $display("  ok : unknown msg_id falls back to \"...\"");

        // =================================================================
        // 6. party indicators after faints
        // =================================================================
        alive_player  = 6'b000110;   // slot 0 fainted
        active_player = 3'd1;
        alive_enemy   = 6'b000100;   // slots 0 and 1 fainted
        active_enemy  = 3'd2;
        msg_id = 6'd13;
        repaint;
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 0, 8'h13, "player slot 0 fainted");
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 1, 8'h12, "player slot 1 active");
        expect_cell(PP_R + 1, PP_C + PARTY_DC + 2, 8'h11, "player slot 2 alive");
        expect_cell(EP_R + 1, EP_C + PARTY_DC + 0, 8'h13, "enemy slot 0 fainted");
        expect_cell(EP_R + 1, EP_C + PARTY_DC + 1, 8'h13, "enemy slot 1 fainted");
        expect_cell(EP_R + 1, EP_C + PARTY_DC + 2, 8'h12, "enemy slot 2 active");
        $display("  ok : party dots track faints and the active creature");

        // a six-creature team fills all six slots
        team_size    = 3'd6;
        alive_player = 6'b111110;
        repaint;
        for (k = 0; k < 6; k = k + 1)
            if (cell_at(PP_R + 1, PP_C + PARTY_DC + k) === 8'h14) begin
                $display("FAIL: slot %0d still shows as unused with team_size 6", k);
                errors = errors + 1;
            end
        $display("  ok : a six-creature team shows six real slots");
        team_size = 3'd3; alive_player = 6'b000111; active_player = 3'd0;

        // =================================================================
        // 7. layer priority and screen boundaries, in the pixel domain
        // =================================================================
        game_state = 3'd1; msg_id = 6'd4; p_hp = 8'd200; p_hp_max = 8'd200;
        repaint;

        // scan the whole logical screen once: hud_on must be 0 outside it,
        // and wherever a character pixel is inked the colour must be COL_TEXT
        lit = 0;
        for (py = 0; py < 244; py = py + 1) begin
            for (px = 0; px < 324; px = px + 1) begin
                x = px[8:0]; y = py[8:0];
                @(posedge clk);
                #1;
                if (hud_x >= 320 || hud_y >= 240) begin
                    if (hud_on !== 1'b0) begin
                        if (errors < 20)
                            $display("FAIL: hud_on set outside the screen at (%0d,%0d)",
                                     hud_x, hud_y);
                        errors = errors + 1;
                    end
                end else begin
                    if (dut.text_pix) begin
                        lit = lit + 1;
                        if (hud_rgb !== 12'hFFF) begin
                            if (errors < 20)
                                $display("FAIL: text pixel at (%0d,%0d) is 0x%03X, not text colour",
                                         hud_x, hud_y, hud_rgb);
                            errors = errors + 1;
                        end
                        if (!hud_on) begin
                            if (errors < 20)
                                $display("FAIL: text pixel at (%0d,%0d) but hud_on low",
                                         hud_x, hud_y);
                            errors = errors + 1;
                        end
                    end
                    // a pixel on the HP bar fill, with no text on it, must
                    // take a bar colour and never the panel plate
                    if (dut.e_bar_fill && !dut.text_pix) begin
                        if (hud_rgb === 12'h013) begin
                            $display("FAIL: panel plate won over the HP bar at (%0d,%0d)",
                                     hud_x, hud_y);
                            errors = errors + 1;
                        end
                    end
                end
            end
        end
        $display("  ok : %0d text pixels, all on top; HP bar beats the panel plate",
                 lit);
        $display("  ok : hud_on stays low outside the 320x240 logical screen");

        if (errors == 0) $display("tb_hud_top: PASS");
        else             $display("tb_hud_top: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
