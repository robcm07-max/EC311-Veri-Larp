`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: btn_led_test_top
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// STANDALONE HARDWARE TEST -- not part of the game.  Set this as the Vivado
// top level when you want to prove on the board that the four game buttons
// really produce one clean pulse per press.  It does NOT replace
// FSM_Verilog/fpga_view.v or any production top level.
//
// A single-clock pulse is 10 ns long, so it cannot be seen on an LED.  Instead
// each pulse TOGGLES an LED.  Press a button once: that LED changes state once.
// Hold it down: the LED does not blink, because a held button must not repeat.
// Press it again: it changes back.  If an LED ever flickers on a single press,
// the debounce time is too short.
//
//      LED[0]  toggles on every btn_up     pulse   (BTNU)
//      LED[1]  toggles on every btn_down   pulse   (BTND)
//      LED[2]  toggles on every btn_select pulse   (BTNC)
//      LED[3]  toggles on every btn_back   pulse   (BTNL)
//      LED[7:4] the debounced LEVELS, so you can see the button is held
//      LED[11:8] a 4-bit count of btn_select presses, as a second check
//      LED[15]  slow heartbeat, proves the clock and the bitstream are alive
//      BTNR     reset
//
// Board: the pin names below follow the Nexys A7 / Nexys 4 DDR constraint
// file, which is what FSM_Verilog/fpga_view.v already uses (CLK100MHZ, 8
// seven-segment anodes).  On a Basys 3 rename CLK100MHZ -> clk, LED -> led,
// and the BTN* names are identical.
//////////////////////////////////////////////////////////////////////////////////

module btn_led_test_top(
    input         CLK100MHZ,
    input         BTNU,          // up
    input         BTND,          // down
    input         BTNC,          // select
    input         BTNL,          // back
    input         BTNR,          // reset
    output [15:0] LED
    );

    wire rst = BTNR;

    wire btn_up, btn_down, btn_select, btn_back;
    wire up_lvl, down_lvl, sel_lvl, back_lvl;

    // 1_000_000 clocks = 10 ms at 100 MHz
    button_input #(.DEBOUNCE_CYCLES(1000000), .CNT_W(20)) u_btns (
        .clk(CLK100MHZ), .rst(rst),
        .btn_up_raw(BTNU), .btn_down_raw(BTND),
        .btn_select_raw(BTNC), .btn_back_raw(BTNL),
        .btn_up(btn_up), .btn_down(btn_down),
        .btn_select(btn_select), .btn_back(btn_back),
        .btn_up_level(up_lvl), .btn_down_level(down_lvl),
        .btn_select_level(sel_lvl), .btn_back_level(back_lvl));

    reg [3:0] toggles;
    reg [3:0] sel_count;
    always @(posedge CLK100MHZ) begin
        if (rst) begin
            toggles   <= 4'd0;
            sel_count <= 4'd0;
        end else begin
            if (btn_up)     toggles[0] <= ~toggles[0];
            if (btn_down)   toggles[1] <= ~toggles[1];
            if (btn_select) toggles[2] <= ~toggles[2];
            if (btn_back)   toggles[3] <= ~toggles[3];
            if (btn_select) sel_count  <= sel_count + 4'd1;
        end
    end

    // heartbeat: 100 MHz / 2^25 is about 1.5 Hz
    reg [24:0] beat;
    always @(posedge CLK100MHZ)
        if (rst) beat <= 25'd0;
        else     beat <= beat + 25'd1;

    assign LED = {beat[24], 3'b000, sel_count,
                  back_lvl, sel_lvl, down_lvl, up_lvl,
                  toggles};

endmodule
