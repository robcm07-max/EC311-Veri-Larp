`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_hud_demo_top
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// End-to-end testbench for the standalone HUD demo: 100 MHz clock in, VGA out.
//
// This is the test that proves the integration contract, and it is the one to
// point at if Person 2 asks "how do I hook this up?":
//
//   1. the VGA timing really is 800 x 525 with correct sync polarity
//   2. frame_start fires exactly once per frame
//   3. the repaint finishes inside vertical blanking, with a measured margin --
//      so the character screen is never read while it is half-written
//   4. ALIGNMENT: at the moment the VGA output registers sample, hud_x / hud_y
//      match the logical pixel being displayed.  That is the claim the demo
//      relies on, checked rather than assumed.
//   5. the HUD claims pixels only inside its panels, and the stand-in
//      background shows everywhere else
//   6. the buttons really move the cursor through the whole chain
//////////////////////////////////////////////////////////////////////////////////

module tb_hud_demo_top;

    reg CLK100MHZ = 1'b0;
    always #5 CLK100MHZ = ~CLK100MHZ;          // 100 MHz

    reg [15:0] SW = 16'h1000;                  // SW[14:12] = game_state = 1 (MENU)
    reg BTNU = 0, BTND = 0, BTNC = 0, BTNL = 0, BTNR = 1;

    wire [15:0] LED;
    wire [3:0]  VGA_R, VGA_G, VGA_B;
    wire        VGA_HS, VGA_VS;

    hud_demo_top dut (
        .CLK100MHZ(CLK100MHZ), .SW(SW),
        .BTNU(BTNU), .BTND(BTND), .BTNC(BTNC), .BTNL(BTNL), .BTNR(BTNR),
        .LED(LED),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS));

    integer errors = 0;

    // ---------------------------------------------------- timing metering --
    integer pix_count     = 0;   // pixel enables in the current line
    integer line_count    = 0;   // lines in the current frame
    integer frames        = 0;
    integer frame_starts  = 0;
    integer hs_low_len    = 0, hs_low_meas = -1;
    integer vs_low_lines  = 0, vs_low_meas = -1;
    integer line_len_meas = -1;

    // repaint margin, measured in pixel enables
    integer busy_pix      = 0;
    integer busy_meas     = -1;
    integer busy_started_in_blank = 1;

    // alignment
    integer align_checked = 0;

    reg vs_d = 1'b1;
    reg hs_d = 1'b1;

    always @(posedge CLK100MHZ) begin
        if (dut.u_vga.pix_en) begin
            // ---- line / frame structure ------------------------------------
            pix_count = pix_count + 1;

            // hsync low width
            if (!VGA_HS) hs_low_len = hs_low_len + 1;
            if (hs_d && !VGA_HS) hs_low_len = 1;
            if (!hs_d && VGA_HS) hs_low_meas = hs_low_len;
            hs_d <= VGA_HS;

            // end of line: the horizontal counter wrapping
            if (dut.u_vga.px == 10'd799) begin
                line_len_meas = pix_count;
                pix_count     = 0;
                line_count    = line_count + 1;
                if (!VGA_VS) vs_low_lines = vs_low_lines + 1;
            end

            // end of frame
            if (dut.u_vga.px == 10'd799 && dut.u_vga.py == 10'd524) begin
                frames       = frames + 1;
                vs_low_meas  = vs_low_lines;
                vs_low_lines = 0;
                if (line_count != 525 && frames > 1) begin
                    $display("FAIL: frame had %0d lines, expected 525", line_count);
                    errors = errors + 1;
                end
                line_count = 0;
            end

            if (dut.u_vga.frame_start) frame_starts = frame_starts + 1;

            // ---- repaint duration, in pixel enables ------------------------
            if (dut.u_hud.hud_busy) begin
                busy_pix = busy_pix + 1;
                // while painting we must be outside the visible area
                if (dut.u_vga.video_on) busy_started_in_blank = 0;
            end else if (busy_pix > 0) begin
                busy_meas = busy_pix;
                busy_pix  = 0;
            end

            // ---- ALIGNMENT: what the output register is about to latch -----
            // hud_x / hud_y must be the logical pixel currently being scanned.
            if (!BTNR && dut.u_vga.video_on) begin
                if (dut.hud_x !== dut.lx || dut.hud_y !== dut.ly) begin
                    if (errors < 10)
                        $display("FAIL: alignment -- scanning logical (%0d,%0d) but HUD answered (%0d,%0d)",
                                 dut.lx, dut.ly, dut.hud_x, dut.hud_y);
                    errors = errors + 1;
                end
                align_checked = align_checked + 1;
            end
        end
    end

    // ---------------------------------------------- pixel content metering --
    integer hud_pixels = 0, bg_pixels = 0;
    integer stray      = 0;

    always @(posedge CLK100MHZ) begin
        if (dut.u_vga.pix_en && dut.u_vga.video_on && !BTNR) begin
            if (dut.hud_on) begin
                hud_pixels = hud_pixels + 1;
                // the HUD must only claim pixels inside one of its four boxes
                if (!(in_enemy_panel(dut.hud_x, dut.hud_y) ||
                      in_player_panel(dut.hud_x, dut.hud_y) ||
                      in_msg_box(dut.hud_x, dut.hud_y) ||
                      in_menu_box(dut.hud_x, dut.hud_y))) begin
                    if (stray < 10)
                        $display("FAIL: HUD claimed (%0d,%0d), which is outside every panel",
                                 dut.hud_x, dut.hud_y);
                    stray  = stray + 1;
                    errors = errors + 1;
                end
            end else begin
                bg_pixels = bg_pixels + 1;
            end
        end
    end

    // the four HUD rectangles, in logical pixels (cells * 8)
    function in_enemy_panel;
        input [8:0] px, py;
        begin in_enemy_panel = (px >=   8) && (px < 184) &&
                               (py >=   8) && (py <  48); end
    endfunction
    function in_player_panel;
        input [8:0] px, py;
        begin in_player_panel = (px >= 136) && (px < 312) &&
                                (py >= 128) && (py < 168); end
    endfunction
    // message box: cols 0..39, rows 23..25  (one line of text)
    function in_msg_box;
        input [8:0] px, py;
        begin in_msg_box = (px >= 0) && (px < 320) &&
                           (py >= 184) && (py < 208); end
    endfunction
    // 2 x 2 move grid: cols 0..39, rows 26..29, MENU state only
    function in_menu_box;
        input [8:0] px, py;
        begin in_menu_box = (px >= 0) && (px < 320) &&
                            (py >= 208) && (py < 240); end
    endfunction

    task wait_frames;
        input integer n;
        integer target;
        begin
            target = frames + n;
            while (frames < target) @(posedge CLK100MHZ);
        end
    endtask

    integer fs0;

    initial begin
        $display("== tb_hud_demo_top ==");

        // ---- reset -------------------------------------------------------
        BTNR = 1'b1;
        repeat (20) @(posedge CLK100MHZ);
        BTNR = 1'b0;

        // let the counters settle, then measure over several frames
        wait_frames(1);
        hud_pixels = 0; bg_pixels = 0; align_checked = 0;
        wait_frames(3);

        // ---- 1. VGA timing ------------------------------------------------
        if (line_len_meas !== 800) begin
            $display("FAIL: line is %0d pixels, expected 800", line_len_meas);
            errors = errors + 1;
        end else begin
            $display("  ok : 800 pixel clocks per line");
        end
        if (hs_low_meas !== 96) begin
            $display("FAIL: hsync low for %0d pixels, expected 96", hs_low_meas);
            errors = errors + 1;
        end else begin
            $display("  ok : hsync is negative polarity, 96 pixels wide");
        end
        if (vs_low_meas !== 2) begin
            $display("FAIL: vsync low for %0d lines, expected 2", vs_low_meas);
            errors = errors + 1;
        end else begin
            $display("  ok : vsync is negative polarity, 2 lines wide");
        end

        // ---- 2. one frame_start per frame ---------------------------------
        fs0 = frame_starts;
        wait_frames(4);
        if ((frame_starts - fs0) !== 4) begin
            $display("FAIL: %0d frame_start pulses over 4 frames",
                     frame_starts - fs0);
            errors = errors + 1;
        end else begin
            $display("  ok : exactly one frame_start pulse per frame");
        end

        // ---- 3. the repaint fits inside vertical blanking -----------------
        // vblank is 45 lines x 800 = 36000 pixel clocks.
        if (busy_meas <= 0) begin
            $display("FAIL: never saw a repaint");
            errors = errors + 1;
        end else if (busy_meas > 36000) begin
            $display("FAIL: repaint took %0d pixel clocks, vblank is only 36000",
                     busy_meas);
            errors = errors + 1;
        end else if (!busy_started_in_blank) begin
            $display("FAIL: the repaint ran while the visible area was being scanned");
            errors = errors + 1;
        end else begin
            $display("  ok : repaint takes %0d of the 36000 pixel clocks of vblank (%0d%% used)",
                     busy_meas, (busy_meas * 100) / 36000);
        end

        // ---- 4. alignment -------------------------------------------------
        if (align_checked < 100000) begin
            $display("FAIL: only %0d pixels were alignment-checked", align_checked);
            errors = errors + 1;
        end else begin
            $display("  ok : hud_x / hud_y matched the scanned pixel for all %0d visible pixels",
                     align_checked);
        end

        // ---- 5. where the HUD draws ---------------------------------------
        $display("  ok : HUD claimed %0d pixels, background showed through on %0d",
                 hud_pixels, bg_pixels);
        if (hud_pixels == 0) begin
            $display("FAIL: the HUD drew nothing");
            errors = errors + 1;
        end
        if (bg_pixels == 0) begin
            $display("FAIL: the HUD covered the whole screen, leaving nothing for sprites");
            errors = errors + 1;
        end

        // ---- 6. the buttons drive the cursor through the whole chain ------
        // the demo uses the production 10 ms debounce, so hold each press
        // long enough for it to be believed
        if (dut.menu_cursor !== 2'd0) begin
            $display("FAIL: cursor should start at 0, is %0d", dut.menu_cursor);
            errors = errors + 1;
        end
        BTND = 1'b1;
        repeat (1_100_000) @(posedge CLK100MHZ);
        BTND = 1'b0;
        repeat (1_100_000) @(posedge CLK100MHZ);
        if (dut.menu_cursor !== 2'd1) begin
            $display("FAIL: after one BTND the cursor is %0d, expected 1",
                     dut.menu_cursor);
            errors = errors + 1;
        end else begin
            $display("  ok : BTND moved the cursor through button_input -> menu_nav -> HUD");
        end

        // and the arrow really moved in the character screen
        wait_frames(2);
        // slot 1 of the 2 x 2 grid is grid row 0, right column:
        // character row 27, cursor column 1 + 19 = 20
        if (dut.u_hud.u_buffer.mem[27 * 40 + 20] !== 8'h10) begin
            $display("FAIL: the arrow did not move to menu slot 1 (cell holds 0x%02X)",
                     dut.u_hud.u_buffer.mem[27 * 40 + 20]);
            errors = errors + 1;
        end else begin
            $display("  ok : the arrow glyph moved to menu slot 1 on screen");
        end

        if (errors == 0) $display("tb_hud_demo_top: PASS");
        else             $display("tb_hud_demo_top: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
