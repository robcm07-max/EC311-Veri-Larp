`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: hud_top
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// The whole HUD as one block: feed it the battle state and the logical pixel
// the VGA scan is on, and it tells you what colour that pixel should be and
// whether the HUD wants to own it at all.
//
// WHAT IS INSIDE
//      hud_composer   paints the 40x30 character screen, once per frame
//      text_buffer    holds that character screen
//      text_renderer  per-pixel font lookup out of the buffer
//      hp_bar  x2     player and enemy HP bars (graphics, not text)
//
// LAYER PRIORITY (highest first), as agreed for the graphics contract:
//      1  text        -- messages, names, HP numbers, menu move names, the
//                        menu cursor arrow, the party dots and the panel
//                        frames (all of these are characters)
//      2  HP bars     -- frame, coloured fill, empty track
//      3  panel fill  -- the dark plate behind each box, so text stays
//                        readable on top of a busy background
//      4  nothing     -- hud_on goes low and Person 2's sprite / background
//                        layers show through untouched
//
// WHEN THE HUD UPDATES
// The character screen is repainted once per frame, during vertical blanking,
// started by the frame_start pulse.  THIS INPUT MUST BE DRIVEN -- tie it to
// Person 2's "start of vertical blanking" pulse.  If it is held low the
// painter never runs and the HUD stays blank.  Everything on screen (text, HP
// bars, panel plates) is drawn from the one snapshot taken at that pulse, so a
// frame can never show a mixture of two different battle states.
//
// PIPELINE / ALIGNMENT -- the one thing the compositor must respect:
// the character RAM and the font ROM both have registered outputs, so
// hud_rgb / hud_on come out LATENCY = 2 pixel clocks after the x / y that
// produced them.  To make that impossible to get wrong, this module also
// outputs hud_x / hud_y: the coordinates the current hud_rgb belongs to.
// Person 2 can either
//      (a) delay the background and sprite layers by 2 pixel clocks, or
//      (b) drive x / y from a counter running 2 pixels ahead of the one used
//          for the other layers,
// and can assert in simulation that hud_x / hud_y match their own layer.
//
// COLOUR FORMAT: RGB444 (12 bits), which is what the VGA connector on both
// the Basys 3 and the Nexys A7 provides (4 resistor-ladder bits per channel).
// If Person 2's compositor settles on a different packing, change only the
// COL_* parameters below -- no logic depends on the width.
//
// COORDINATES: logical game pixels, 320 x 240.  At 640x480 the compositor
// drops the low bit of each physical counter, so one logical pixel is a 2x2
// block on the monitor.
//
// Clock: system clock (the same one everything else uses -- there is no
// separate pixel clock domain in this block; gate the coordinate counters
// with a pixel enable instead).
//////////////////////////////////////////////////////////////////////////////////

module hud_top #(
    // ---- character grid --------------------------------------------------
    parameter COLS        = 40,
    parameter ROWS        = 30,
    parameter AW          = 11,

    // ---- layout in character cells (must match hud_composer) -------------
    // Screen layout from the rules spec section 7, in 8x8 character cells:
    //   enemy box  x 16,  y 16                  -> col 2,  row 2,  18 x 5
    //   player box x 168, y 112                 -> col 21, row 14, 18 x 5
    //   text box   x 8, y 168, 304 wide, 64 tall-> col 1,  row 21, 38 x 8
    parameter EP_C        = 2,
    parameter EP_R        = 2,
    parameter PP_C        = 21,
    parameter PP_R        = 14,
    parameter PANEL_W     = 18,
    parameter PANEL_H     = 5,
    // Offsets inside the 18-cell-wide panel (cells 0 and 17 are the border):
    //   row+1 : name (1..10)   party dots (11..16)
    //   row+2 : "HP" (1..2)    HP bar     (from cell 4)
    //   row+3 : HP numbers (1..7)
    parameter NAME_DC     = 1,
    parameter PARTY_DC    = 11,
    parameter HPN_DC      = 1,
    parameter MSG_C       = 1,     // the one bottom text box: it holds the
    parameter MSG_R       = 21,    // message line AND the 2 x 2 move grid
    parameter MSG_H       = 8,
    parameter MSG_W       = 38,

    // ---- HP bar geometry, in logical pixels ------------------------------
    // The bars sit on panel row +2, to the right of the "HP" label:
    //   enemy : cells (EP_C+5 .. EP_C+19, EP_R+2)
    //   player: cells (PP_C+5 .. PP_C+19, PP_R+2)
    // The bar sits on the "HP" row, starting after the label (panel cell 4)
    // and running to the last content cell (16), so 13 cells = 104 pixels.
    parameter BAR_W       = 104,
    parameter BAR_H       = 6,
    parameter E_BAR_X     = (EP_C + 4) * 8,
    parameter E_BAR_Y     = (EP_R + 2) * 8 + 1,
    parameter P_BAR_X     = (PP_C + 4) * 8,
    parameter P_BAR_Y     = (PP_R + 2) * 8 + 1,

    parameter SLOTS       = 6,
    parameter HP_W        = 8,

    // ---- palette, RGB444 -------------------------------------------------
    parameter [11:0] COL_TEXT   = 12'hFFF,   // white
    parameter [11:0] COL_PANEL  = 12'h013,   // dark navy plate
    parameter [11:0] COL_BFRAME = 12'hFFF,   // HP bar outline
    parameter [11:0] COL_TRACK  = 12'h333,   // empty part of the bar
    parameter [11:0] COL_GREEN  = 12'h0E4,
    parameter [11:0] COL_YELLOW = 12'hEE2,
    parameter [11:0] COL_RED    = 12'hE22
)(
    input                  clk,
    input                  rst,
    input                  frame_start,    // start of vertical blanking

    // ---- battle state (straight off main_fsm unless noted) ---------------
    input  [2:0]           p_id,
    input  [2:0]           e_id,
    input  [HP_W-1:0]      p_hp,
    input  [HP_W-1:0]      p_hp_max,
    input  [HP_W-1:0]      e_hp,
    input  [HP_W-1:0]      e_hp_max,
    input  [5:0]           msg_id,
    input  [2:0]           arg_a,
    input  [4:0]           arg_b,
    input  [2:0]           game_state,     // 1 == MOVE_SELECTION
    input  [1:0]           menu_cursor,    // from menu_nav (Person 4)
    input  [SLOTS-1:0]     alive_player,
    input  [SLOTS-1:0]     alive_enemy,
    input  [2:0]           active_player,
    input  [2:0]           active_enemy,
    input  [2:0]           team_size,

    // ---- pixel interface -------------------------------------------------
    input  [8:0]           x,              // logical pixel, 0..319
    input  [8:0]           y,              // logical pixel, 0..239
    output [11:0]          hud_rgb,        // valid 2 clocks after x / y
    output                 hud_on,         // 1 = HUD owns this pixel
    output [8:0]           hud_x,          // the coordinates hud_rgb is for
    output [8:0]           hud_y,
    output                 hud_busy        // repaint in flight (debug/status)
    );

    localparam LATENCY = 2;                 // pixel clocks, see header

    // game_state, from the rules spec:
    //   0 TITLE    background + title text only -- no HP panels
    //   1 MENU     sprites, HP bars, names, move menu, prompt message
    //   2 MESSAGE  sprites, HP bars, names, message box
    //   3 WIN      sprites, HP bars, win message
    //   4 LOSE     sprites, HP bars, lose message
    // The spec lists HP bars for WIN and LOSE, so the info panels (which carry
    // the bars, the names and the numbers) stay up for every state except the
    // title screen.
    wire menu_active = (game_state == 3'd1);
    wire show_panels = (game_state != 3'd0);

    // the snapshot the current frame is being painted from
    wire [HP_W-1:0] s_p_hp, s_p_hp_max, s_e_hp, s_e_hp_max;
    wire            s_menu_active, s_show_panels;

    // ------------------------------------------- character screen + text --
    wire              we;
    wire [AW-1:0]     waddr, raddr;
    wire [7:0]        wdata, rdata;

    hud_composer #(
        .COLS(COLS), .ROWS(ROWS), .AW(AW),
        .EP_C(EP_C), .EP_R(EP_R), .PP_C(PP_C), .PP_R(PP_R),
        .PANEL_W(PANEL_W), .PANEL_H(PANEL_H),
        .NAME_DC(NAME_DC), .PARTY_DC(PARTY_DC), .HPN_DC(HPN_DC),
        .MSG_C(MSG_C), .MSG_R(MSG_R), .MSG_H(MSG_H), .MSG_W(MSG_W),
        .SLOTS(SLOTS), .HP_W(HP_W)
    ) u_composer (
        .clk(clk), .rst(rst),
        .p_id(p_id), .e_id(e_id),
        .p_hp(p_hp), .p_hp_max(p_hp_max),
        .e_hp(e_hp), .e_hp_max(e_hp_max),
        .msg_id(msg_id), .arg_a(arg_a), .arg_b(arg_b),
        .menu_active(menu_active), .show_panels(show_panels),
        .menu_cursor(menu_cursor),
        .alive_player(alive_player), .alive_enemy(alive_enemy),
        .active_player(active_player), .active_enemy(active_enemy),
        .team_size(team_size),
        .frame_start(frame_start), .busy(hud_busy),
        .we(we), .waddr(waddr), .wdata(wdata),
        .snap_p_hp(s_p_hp), .snap_p_hp_max(s_p_hp_max),
        .snap_e_hp(s_e_hp), .snap_e_hp_max(s_e_hp_max),
        .snap_menu_active(s_menu_active),
        .snap_show_panels(s_show_panels));

    text_buffer #(.COLS(COLS), .ROWS(ROWS), .AW(AW)) u_buffer (
        .clk(clk),
        .we(we), .waddr(waddr), .wdata(wdata),
        .raddr(raddr), .rdata(rdata));

    wire       text_pix, in_range;
    wire [8:0] x_d, y_d;

    text_renderer #(.COLS(COLS), .ROWS(ROWS), .AW(AW)) u_text (
        .clk(clk), .x(x), .y(y),
        .char_addr(raddr), .char_code(rdata),
        .text_pix(text_pix), .x_dly(x_d), .y_dly(y_d),
        .in_range(in_range));

    assign hud_x = x_d;
    assign hud_y = y_d;

    // ----------------------------------------------------------- HP bars --
    // Driven from the DELAYED coordinates, so everything in this module is
    // automatically on the same pixel as the text.
    wire e_bar_frame_r, e_bar_fill_r, e_bar_empty_r;
    wire p_bar_frame_r, p_bar_fill_r, p_bar_empty_r;
    wire [1:0] e_bar_col, p_bar_col;

    // gated with the panels: the title screen shows neither
    wire e_bar_frame = e_bar_frame_r & s_show_panels;
    wire e_bar_fill  = e_bar_fill_r  & s_show_panels;
    wire e_bar_empty = e_bar_empty_r & s_show_panels;
    wire p_bar_frame = p_bar_frame_r & s_show_panels;
    wire p_bar_fill  = p_bar_fill_r  & s_show_panels;
    wire p_bar_empty = p_bar_empty_r & s_show_panels;

    hp_bar #(.X0(E_BAR_X), .Y0(E_BAR_Y), .W(BAR_W), .H(BAR_H), .HP_W(HP_W))
        u_ebar (.clk(clk), .rst(rst),
                .hp(s_e_hp), .hp_max(s_e_hp_max), .x(x_d), .y(y_d),
                .frame_pix(e_bar_frame_r), .fill_pix(e_bar_fill_r),
                .empty_pix(e_bar_empty_r), .color_sel(e_bar_col));

    hp_bar #(.X0(P_BAR_X), .Y0(P_BAR_Y), .W(BAR_W), .H(BAR_H), .HP_W(HP_W))
        u_pbar (.clk(clk), .rst(rst),
                .hp(s_p_hp), .hp_max(s_p_hp_max), .x(x_d), .y(y_d),
                .frame_pix(p_bar_frame_r), .fill_pix(p_bar_fill_r),
                .empty_pix(p_bar_empty_r), .color_sel(p_bar_col));

    // ------------------------------------------------ panel backgrounds ---
    // Same rectangles hud_composer draws frames around, expressed in pixels.
    function in_box_px;
        input [8:0] px, py;
        input integer c0, r0, w, h;
        begin
            in_box_px = (px >= c0*8) && (px < (c0 + w)*8) &&
                        (py >= r0*8) && (py < (r0 + h)*8);
        end
    endfunction

    // The HUD claims exactly three rectangles: the two info panels and the
    // bottom text box (which contains the move menu).  Everything else on
    // screen belongs to Person 2's background and Person 3's sprites.
    wire panel_hit =
          (s_show_panels & in_box_px(x_d, y_d, EP_C, EP_R, PANEL_W, PANEL_H))
        | (s_show_panels & in_box_px(x_d, y_d, PP_C, PP_R, PANEL_W, PANEL_H))
        | in_box_px(x_d, y_d, MSG_C, MSG_R, MSG_W, MSG_H);

    // ------------------------------------------------------- layer mux ----
    wire bar_any = e_bar_frame | e_bar_fill | e_bar_empty |
                   p_bar_frame | p_bar_fill | p_bar_empty;

    function [11:0] bar_colour;
        input [1:0] sel;
        begin
            case (sel)
                2'd0:    bar_colour = COL_GREEN;
                2'd1:    bar_colour = COL_YELLOW;
                2'd2:    bar_colour = COL_RED;
                default: bar_colour = COL_TRACK;   // zero HP reads as empty
            endcase
        end
    endfunction

    reg [11:0] rgb_r;
    always @(*) begin
        if (text_pix)               rgb_r = COL_TEXT;        // layer 1
        else if (e_bar_frame |
                 p_bar_frame)       rgb_r = COL_BFRAME;      // layer 2
        else if (e_bar_fill)        rgb_r = bar_colour(e_bar_col);
        else if (p_bar_fill)        rgb_r = bar_colour(p_bar_col);
        else if (e_bar_empty |
                 p_bar_empty)       rgb_r = COL_TRACK;
        else                        rgb_r = COL_PANEL;       // layer 3
    end

    assign hud_rgb = rgb_r;
    assign hud_on  = in_range & (text_pix | bar_any | panel_hit);

endmodule
