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
    localparam EP_C = 2,  EP_R = 2,  PP_C = 21, PP_R = 14;
    localparam NAME_DC = 1, PARTY_DC = 11, HPN_DC = 1;
    // spec: text box at x 8, y 168, 304 wide, 64 tall -> col 1, row 21, 38 x 8
    localparam MSG_C = 1, MSG_R = 21, MSG_H = 8, MSG_W = 38;
    localparam MSG_TEXT_R = MSG_R + 2, MSG_TEXT_C = MSG_C + 1, MSG_LINES = 1;
    // the 2 x 2 move grid lives inside that same box
    localparam MENU_ROW0 = 25, MENU_PITCH = 18;
    localparam MENU_CUR_C = MSG_C + 2, MENU_NAME_C = MSG_C + 4;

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
        input [8*40-1:0] want;      // wide enough for a full 38-column row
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
            for (c = MSG_C + 1; c < MSG_C + MSG_W - 1; c = c + 1) begin
                if (cell_at(MSG_R, c) !== 8'h18) begin
                    $display("FAIL: message spilled onto the box top at col %0d", c);
                    errors = errors + 1;
                end
            end
            for (r = MSG_TEXT_R; r < MSG_TEXT_R + MSG_LINES; r = r + 1) begin
                if (cell_at(r, MSG_C) !== 8'h19) begin
                    $display("FAIL: message spilled onto the left border, row %0d", r);
                    errors = errors + 1;
                end
                if (cell_at(r, MSG_C + MSG_W - 1) !== 8'h19) begin
                    $display("FAIL: message spilled onto the right border, row %0d", r);
                    errors = errors + 1;
                end
            end
            // and the bottom border of the box is intact, i.e. the message
            // really did stay on its single line
            for (c = MSG_C + 1; c < MSG_C + MSG_W - 1; c = c + 1) begin
                if (cell_at(MSG_R + MSG_H - 1, c) !== 8'h18) begin
                    $display("FAIL: message spilled onto the box bottom at col %0d", c);
                    errors = errors + 1;
                end
            end
        end
    endtask

    function integer slot_row; input integer k; begin slot_row = MENU_ROW0 + (k / 2); end endfunction
    function integer slot_cur;  input integer k; begin slot_cur  = MENU_CUR_C  + (k % 2) * MENU_PITCH; end endfunction
    function integer slot_name; input integer k; begin slot_name = MENU_NAME_C + (k % 2) * MENU_PITCH; end endfunction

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
        expect_text(EP_R + 2, EP_C + 1, 2, "HP");
        expect_text(PP_R + 2, PP_C + 1, 2, "HP");

        // Gengar's four moves, from csv_stuff/moves.csv ids 0..3
        expect_text(slot_row(0), slot_name(0), 4,  "Lick");
        expect_text(slot_row(1), slot_name(1), 11, "Shadow Ball");
        expect_text(slot_row(2), slot_name(2), 11, "Dream Eater");
        expect_text(slot_row(3), slot_name(3), 10, "Nasty Plot");

        // the menu prompt, with the creature name substituted.  The spec
        // fixes a message at ONE line, and the box is 38 characters wide, so
        // this must all fit on row MSG_TEXT_R with nothing below it.
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 20, "What will Gengar do?");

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
                    if (cell_at(slot_row(k), slot_cur(k)) !== 8'h10) begin
                        $display("FAIL: cursor %0d: no arrow on slot %0d", i, k);
                        errors = errors + 1;
                    end
                end else begin
                    if (cell_at(slot_row(k), slot_cur(k)) !== 8'h20) begin
                        $display("FAIL: cursor %0d: stray arrow on slot %0d", i, k);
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
        expect_text(slot_row(0), slot_name(0), 12, "Quick Attack");
        expect_text(slot_row(1), slot_name(1), 11, "Thunderbolt");
        expect_text(slot_row(2), slot_name(2), 7,  "Thunder");
        expect_text(slot_row(3), slot_name(3), 7,  "Work Up");

        p_id = 3'd5;                          // Caterpie, moves 20..23
        repaint;
        expect_text(slot_row(1), slot_name(1), 8,  "Bug Bite");
        expect_text(slot_row(2), slot_name(2), 12, "Struggle Bug");
        $display("  ok : move names change with the active creature");

        // the longest move name must not reach the menu box border, and the
        // left cell must not run into the right one
        if (cell_at(slot_row(2), MSG_C + MSG_W - 1) !== 8'h19) begin
            $display("FAIL: a move name overran the menu box border");
            errors = errors + 1;
        end
        if (cell_at(slot_row(2), slot_cur(3) - 1) !== 8'h20) begin
            $display("FAIL: the left menu cell ran into the right one");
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
            for (px = MSG_TEXT_C; px <= MSG_C + MSG_W - 2; px = px + 1)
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

        // ---- exact wording, against the rules spec section 8 table ------
        msg_id = 6'd1;  repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 21, "Press SELECT to start");
        msg_id = 6'd2;  arg_a = 3'd2; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 22, "Foe sends out Snorlax!");
        msg_id = 6'd3;  arg_a = 3'd0; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 11, "Go! Gengar!");
        msg_id = 6'd5;  arg_a = 3'd0; arg_b = 5'd1;  repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 24, "Gengar used Shadow Ball!");
        dump_screen("MSG_PLAYER_USED, full width one-line message box");
        msg_id = 6'd7;  repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 23, "Gengar's attack missed!");
        msg_id = 6'd9;  repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 21, "Gengar's Attack rose!");
        msg_id = 6'd13; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 15, "Gengar fainted!");
        msg_id = 6'd15; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 19, "You won the battle!");
        msg_id = 6'd16; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 22, "You lost the battle...");
        msg_id = 6'd17; repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 26, "Press SELECT to play again");
        $display("  ok : wording matches the rules spec section 8 table");

        // the worst case the spec calls out: 32 characters on one line
        msg_id = 6'd6; arg_a = 3'd1; arg_b = 5'd18;    // Lickitung / Destiny Bond
        repaint;
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 32, "Foe Lickitung used Destiny Bond!");
        check_msg_inside_box;
        $display("  ok : the 32-character worst case fits on one line");

        msg_id = 6'd12; arg_a = 3'd4; repaint;         // Wobbuffet
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 32, "Foe Wobbuffet's Attack is maxed!");
        check_msg_inside_box;
        $display("  ok : creature and move names are substituted dynamically");

        // ---- the reserved id ranges must stay safe ----------------------
        // 18..31 are reserved for more base-game messages and 32..63 for the
        // extras.  Until Person 1 defines them they must render the fallback,
        // never garbage.
        for (i = 18; i < 64; i = i + 1) begin
            msg_id = i[5:0];
            repaint;
            if (cell_at(MSG_TEXT_R, MSG_TEXT_C) !== 8'h2E ||
                cell_at(MSG_TEXT_R, MSG_TEXT_C+1) !== 8'h2E ||
                cell_at(MSG_TEXT_R, MSG_TEXT_C+2) !== 8'h2E) begin
                $display("FAIL: reserved msg_id %0d did not render the fallback", i);
                errors = errors + 1;
            end
            check_msg_inside_box;
        end
        $display("  ok : all 46 reserved msg_id values 18..63 render \"...\" safely");

        // =================================================================
        // 5b. game_state layers (rules spec, game_state table)
        // =================================================================
        p_id = 3'd0; e_id = 3'd2;
        p_hp = 8'd200; p_hp_max = 8'd200;
        e_hp = 8'd244; e_hp_max = 8'd244;

        // TITLE: background and title text only -- NO HP panels
        game_state = 3'd0; msg_id = 6'd1;
        repaint;
        dump_screen("game_state 0 TITLE: no HP panels");
        expect_text(MSG_TEXT_R, MSG_TEXT_C, 21, "Press SELECT to start");
        for (k = 0; k < 40; k = k + 1) begin
            if (cell_at(EP_R, k) !== 8'h20 || cell_at(PP_R, k) !== 8'h20) begin
                $display("FAIL: TITLE still drew an info panel border at col %0d", k);
                errors = errors + 1;
            end
        end
        if (cell_at(EP_R + 1, EP_C + NAME_DC) !== 8'h20 ||
            cell_at(PP_R + 3, PP_C + HPN_DC) !== 8'h20) begin
            $display("FAIL: TITLE still drew a creature name or HP number");
            errors = errors + 1;
        end
        // and no menu either
        for (k = 0; k < 4; k = k + 1)
            if (cell_at(slot_row(k), slot_cur(k)) !== 8'h20) begin
                $display("FAIL: TITLE drew the move menu");
                errors = errors + 1;
            end
        $display("  ok : TITLE shows only the title text, no panels and no menu");

        // MESSAGE / WIN / LOSE: panels back, still no menu
        for (i = 2; i <= 4; i = i + 1) begin
            game_state = i[2:0];
            msg_id = (i == 3) ? 6'd15 : ((i == 4) ? 6'd16 : 6'd13);
            repaint;
            if (cell_at(EP_R + 1, EP_C + NAME_DC) === 8'h20) begin
                $display("FAIL: game_state %0d lost the enemy name", i);
                errors = errors + 1;
            end
            if (cell_at(PP_R + 3, PP_C + HPN_DC) === 8'h20) begin
                $display("FAIL: game_state %0d lost the player HP numbers", i);
                errors = errors + 1;
            end
            for (k = 0; k < 4; k = k + 1)
                if (cell_at(slot_row(k), slot_cur(k)) !== 8'h20) begin
                    $display("FAIL: game_state %0d drew the move menu", i);
                    errors = errors + 1;
                end
        end
        $display("  ok : MESSAGE / WIN / LOSE keep the HP panels and hide the menu");

        // the menu really is back in MENU
        game_state = 3'd1; msg_id = 6'd4;
        repaint;
        if (cell_at(slot_row(menu_cursor), slot_cur(menu_cursor)) !== 8'h10) begin
            $display("FAIL: MENU did not bring the move menu back");
            errors = errors + 1;
        end
        $display("  ok : MENU brings the move menu back");

        // =================================================================
        // 5c. creature IDs 6 and 7 are NOT creatures
        // The rules spec section 3 says "IDs 6 and 7 are not creatures.
        // Everything that reads an ID must treat them as empty."  So the
        // name, the move menu and any {MON} substitution must come out blank
        // rather than as garbage.
        // =================================================================
        game_state = 3'd1; msg_id = 6'd4; menu_cursor = 2'd0;
        for (i = 6; i <= 7; i = i + 1) begin
            p_id = i[2:0]; e_id = i[2:0]; arg_a = i[2:0];
            arg_b = {i[2:0], 2'd1};        // a move id of a non-creature, 25 / 29
            repaint;

            // both creature names blank
            for (k = 0; k < 10; k = k + 1) begin
                if (cell_at(EP_R + 1, EP_C + NAME_DC + k) !== 8'h20 ||
                    cell_at(PP_R + 1, PP_C + NAME_DC + k) !== 8'h20) begin
                    $display("FAIL: creature id %0d printed a name", i);
                    errors = errors + 1;
                end
            end
            // all four move names blank
            for (k = 0; k < 4; k = k + 1) begin
                for (px = 0; px < 12; px = px + 1)
                    if (cell_at(slot_row(k), slot_name(k) + px) !== 8'h20) begin
                        $display("FAIL: creature id %0d printed a move name in slot %0d",
                                 i, k);
                        errors = errors + 1;
                    end
            end
            // the message still renders, just with an empty {MON}
            check_msg_inside_box;
        end
        $display("  ok : creature ids 6 and 7 render as empty, as the spec requires");

        // every REAL creature id 0..5 must print a non-empty name and four
        // non-empty move names -- the roster in csv_stuff must be complete
        for (i = 0; i <= 5; i = i + 1) begin
            p_id = i[2:0]; e_id = i[2:0]; arg_a = i[2:0];
            repaint;
            if (cell_at(PP_R + 1, PP_C + NAME_DC) === 8'h20) begin
                $display("FAIL: creature id %0d has no name", i);
                errors = errors + 1;
            end
            for (k = 0; k < 4; k = k + 1)
                if (cell_at(slot_row(k), slot_name(k)) === 8'h20) begin
                    $display("FAIL: creature id %0d slot %0d has no move name", i, k);
                    errors = errors + 1;
                end
        end
        $display("  ok : all 6 creatures 0..5 have a name and 4 move names");

        // the two teams the spec fixes, by name:
        //   player  Gengar (0), Pikachu (3), Caterpie (5)
        //   enemy   Snorlax (2), Lickitung (1), Wobbuffet (4)
        p_id = 3'd0; e_id = 3'd2; repaint;
        expect_text(PP_R + 1, PP_C + NAME_DC, 6, "Gengar");
        expect_text(EP_R + 1, EP_C + NAME_DC, 7, "Snorlax");
        p_id = 3'd3; e_id = 3'd1; repaint;
        expect_text(PP_R + 1, PP_C + NAME_DC, 7, "Pikachu");
        expect_text(EP_R + 1, EP_C + NAME_DC, 9, "Lickitung");
        p_id = 3'd5; e_id = 3'd4; repaint;
        expect_text(PP_R + 1, PP_C + NAME_DC, 8, "Caterpie");
        expect_text(EP_R + 1, EP_C + NAME_DC, 9, "Wobbuffet");
        $display("  ok : both team rosters print the names the spec lists");

        p_id = 3'd0; e_id = 3'd2; arg_a = 3'd0; arg_b = 5'd1;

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
        menu_cursor = 2'd0;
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
