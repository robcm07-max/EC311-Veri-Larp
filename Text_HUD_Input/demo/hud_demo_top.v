`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: hud_demo_top
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// STANDALONE HUD DEMONSTRATION -- not the production top level.
//
// Set this as the Vivado top when you want to put the HUD on a monitor and
// poke at every value by hand, without needing main_fsm, the sprites or the
// real VGA compositor to be finished.  It does NOT touch, replace or depend on
// FSM_Verilog/fpga_view.v.
//
// HOW TO DRIVE IT
// ---------------
// SW[11:8] picks WHICH value you are editing, SW[7:0] is the new value, and
// BTNC writes it in.  LED[7:0] always shows the current contents of whichever
// value SW[11:8] is pointing at, so you can see what you are doing.
//
//      SW[11:8]   field being edited          value taken from
//      --------   -------------------------   ----------------
//         0       player current HP           SW[7:0]
//         1       player max HP               SW[7:0]
//         2       enemy current HP            SW[7:0]
//         3       enemy max HP                SW[7:0]
//         4       message id                  SW[5:0]
//         5       player creature id          SW[2:0]
//         6       enemy creature id           SW[2:0]
//         7       message arg_a (creature)    SW[2:0]
//         8       message arg_b (move)        SW[4:0]
//         9       alive_player bit mask       SW[5:0]
//        10       alive_enemy  bit mask       SW[5:0]
//        11       active player slot          SW[2:0]
//        12       active enemy  slot          SW[2:0]
//        13       team size (3..6)            SW[2:0]
//
//      SW[14:12]  game_state, straight from the rules spec:
//                 0 TITLE    background + title text only, no HP panels
//                 1 MENU     HP panels + the 2 x 2 move menu + prompt
//                 2 MESSAGE  HP panels + message box
//                 3 WIN      HP panels + win message
//                 4 LOSE     HP panels + lose message
//
//      BTNU / BTND   move the menu cursor (through menu_nav, exactly as the
//                    real game will)
//      BTNC          "select": writes the SW value into the chosen field, and
//                    also arms the move in menu_nav
//      BTNL          "back"
//      BTNR          reset -- also reloads a sensible starting battle
//                    (Gengar at full HP vs Snorlax at full HP)
//      LED[15]       heartbeat
//      LED[14]       high while the HUD is repainting (should look constantly
//                    on, since it repaints every frame)
//
// Everything outside the HUD panels is painted a flat test colour, standing in
// for the background and sprites that Person 2's compositor will put there.
// That makes it obvious exactly which pixels the HUD claims, which is the
// contract between us.
//
// Board: Nexys A7 / Nexys 4 DDR pin names (same family as the existing
// FSM_Verilog/fpga_view.v).  On a Basys 3 rename:
//      CLK100MHZ -> clk    SW -> sw    LED -> led
//      VGA_R/G/B -> vgaRed/vgaGreen/vgaBlue    VGA_HS/VS -> Hsync/Vsync
//////////////////////////////////////////////////////////////////////////////////

module hud_demo_top(
    input         CLK100MHZ,
    input  [15:0] SW,
    input         BTNU,
    input         BTND,
    input         BTNC,
    input         BTNL,
    input         BTNR,
    output [15:0] LED,
    output [3:0]  VGA_R,
    output [3:0]  VGA_G,
    output [3:0]  VGA_B,
    output        VGA_HS,
    output        VGA_VS
    );

    wire clk = CLK100MHZ;
    wire rst = BTNR;

    // ---------------------------------------------------------- buttons ---
    wire btn_up, btn_down, btn_select, btn_back;
    button_input #(.DEBOUNCE_CYCLES(1000000), .CNT_W(20)) u_btns (
        .clk(clk), .rst(rst),
        .btn_up_raw(BTNU), .btn_down_raw(BTND),
        .btn_select_raw(BTNC), .btn_back_raw(BTNL),
        .btn_up(btn_up), .btn_down(btn_down),
        .btn_select(btn_select), .btn_back(btn_back),
        .btn_up_level(), .btn_down_level(),
        .btn_select_level(), .btn_back_level());

    // game_state comes straight off three switches, so every one of the five
    // states in the rules spec can be shown by hand.  5..7 are not defined by
    // the spec; they fall through to the same handling as MESSAGE.
    wire [2:0] game_state = SW[14:12];
    wire       menu_mode  = (game_state == 3'd1);

    // ------------------------------------------------------ menu cursor ---
    wire [1:0] menu_cursor;
    menu_nav u_nav (
        .clk(clk), .rst(rst),
        .btn_up(btn_up), .btn_down(btn_down),
        .btn_select(btn_select), .btn_back(btn_back),
        .menu_active(menu_mode),
        .menu_cursor(menu_cursor),
        .selection(), .select_pulse(), .back_pulse());

    // ------------------------------------------- the editable battle state --
    reg [7:0] p_hp, p_hp_max, e_hp, e_hp_max;
    reg [5:0] msg_id;
    reg [2:0] p_id, e_id, arg_a;
    reg [4:0] arg_b;
    reg [5:0] alive_player, alive_enemy;
    reg [2:0] active_player, active_enemy, team_size;

    always @(posedge clk) begin
        if (rst) begin
            // a believable opening position, so the demo shows something
            // sensible the moment it is programmed
            p_id          <= 3'd0;        // Gengar
            e_id          <= 3'd2;        // Snorlax
            p_hp          <= 8'd200;
            p_hp_max      <= 8'd200;
            e_hp          <= 8'd244;
            e_hp_max      <= 8'd244;
            msg_id        <= 6'd4;        // MSG_MENU_PROMPT
            arg_a         <= 3'd0;
            arg_b         <= 5'd1;        // Shadow Ball
            alive_player  <= 6'b000111;
            alive_enemy   <= 6'b000111;
            active_player <= 3'd0;
            active_enemy  <= 3'd0;
            team_size     <= 3'd3;
        end else if (btn_select) begin
            case (SW[11:8])
                4'd0:  p_hp          <= SW[7:0];
                4'd1:  p_hp_max      <= SW[7:0];
                4'd2:  e_hp          <= SW[7:0];
                4'd3:  e_hp_max      <= SW[7:0];
                4'd4:  msg_id        <= SW[5:0];
                4'd5:  p_id          <= SW[2:0];
                4'd6:  e_id          <= SW[2:0];
                4'd7:  arg_a         <= SW[2:0];
                4'd8:  arg_b         <= SW[4:0];
                4'd9:  alive_player  <= SW[5:0];
                4'd10: alive_enemy   <= SW[5:0];
                4'd11: active_player <= SW[2:0];
                4'd12: active_enemy  <= SW[2:0];
                4'd13: team_size     <= SW[2:0];
                default: ;                      // nothing to edit
            endcase
        end
    end

    // echo the selected field back on the LEDs
    reg [7:0] field_echo;
    always @(*) begin
        case (SW[11:8])
            4'd0:  field_echo = p_hp;
            4'd1:  field_echo = p_hp_max;
            4'd2:  field_echo = e_hp;
            4'd3:  field_echo = e_hp_max;
            4'd4:  field_echo = {2'b0, msg_id};
            4'd5:  field_echo = {5'b0, p_id};
            4'd6:  field_echo = {5'b0, e_id};
            4'd7:  field_echo = {5'b0, arg_a};
            4'd8:  field_echo = {3'b0, arg_b};
            4'd9:  field_echo = {2'b0, alive_player};
            4'd10: field_echo = {2'b0, alive_enemy};
            4'd11: field_echo = {5'b0, active_player};
            4'd12: field_echo = {5'b0, active_enemy};
            4'd13: field_echo = {5'b0, team_size};
            default: field_echo = 8'h00;
        endcase
    end

    // ------------------------------------------------------- VGA timing ---
    wire        pix_en, frame_start, hsync, vsync, video_on;
    wire [8:0]  lx, ly;
    vga_sync_640x480 u_vga (
        .clk(clk), .rst(rst),
        .pix_en(pix_en), .px(), .py(), .lx(lx), .ly(ly),
        .frame_start(frame_start),
        .hsync(hsync), .vsync(vsync), .video_on(video_on));

    // ------------------------------------------------------------- HUD ----
    wire [11:0] hud_rgb;
    wire        hud_on, hud_busy;
    wire [8:0]  hud_x, hud_y;

    hud_top u_hud (
        .clk(clk), .rst(rst), .frame_start(frame_start),
        .p_id(p_id), .e_id(e_id),
        .p_hp(p_hp), .p_hp_max(p_hp_max),
        .e_hp(e_hp), .e_hp_max(e_hp_max),
        .msg_id(msg_id), .arg_a(arg_a), .arg_b(arg_b),
        .game_state(game_state), .menu_cursor(menu_cursor),
        .alive_player(alive_player), .alive_enemy(alive_enemy),
        .active_player(active_player), .active_enemy(active_enemy),
        .team_size(team_size),
        .x(lx), .y(ly),
        .hud_rgb(hud_rgb), .hud_on(hud_on),
        .hud_x(hud_x), .hud_y(hud_y), .hud_busy(hud_busy));

    // ---------------------------------------------- stand-in compositor ---
    // Person 2's real compositor goes here.  For the demo, anything the HUD
    // does not claim is painted a flat mid-grey-green, so the boundary between
    // "HUD" and "everything else" is obvious on the monitor.
    localparam [11:0] COL_STANDIN = 12'h596;

    wire [11:0] pixel = hud_on ? hud_rgb : COL_STANDIN;

    // Output registers, clocked on the pixel tick.  hud_top settles 2 system
    // clocks after x / y and a pixel lasts 4, so sampling here needs no extra
    // alignment -- see the note in vga_sync_640x480.v.
    reg [11:0] rgb_q;
    reg        hs_q, vs_q;
    always @(posedge clk) begin
        if (rst) begin
            rgb_q <= 12'h000;
            hs_q  <= 1'b1;
            vs_q  <= 1'b1;
        end else if (pix_en) begin
            rgb_q <= video_on ? pixel : 12'h000;   // blank outside the frame
            hs_q  <= hsync;
            vs_q  <= vsync;
        end
    end

    assign VGA_R  = rgb_q[11:8];
    assign VGA_G  = rgb_q[7:4];
    assign VGA_B  = rgb_q[3:0];
    assign VGA_HS = hs_q;
    assign VGA_VS = vs_q;

    // ------------------------------------------------------------- LEDs ---
    reg [24:0] beat;
    always @(posedge clk)
        if (rst) beat <= 25'd0;
        else     beat <= beat + 25'd1;

    assign LED = {beat[24], hud_busy, game_state[1:0], SW[11:8], field_echo};

endmodule
