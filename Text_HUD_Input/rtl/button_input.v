`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: button_input
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// The four game buttons, synchronised, debounced and turned into single-clock
// pulses.  This is the only block in the design that touches the raw button
// pads, so there is exactly one clock domain and no generated clocks.
//
// Board mapping (Nexys A7 / Basys 3 -- both use the same BTN* names):
//      BTNU  ->  btn_up        move the menu cursor up
//      BTND  ->  btn_down      move the menu cursor down
//      BTNC  ->  btn_select    confirm / advance the message
//      BTNL  ->  btn_back      cancel / go back
//
// NOTE on the existing design: FSM_Verilog/fpga_view.v currently uses BTNU as
// the global reset and BTNC as "confirm".  To keep BTNU free for the cursor,
// the integration top level should move reset to BTNR (see the README,
// "Integrating with Person 1's FSM").  Nothing in that file was changed.
//////////////////////////////////////////////////////////////////////////////////

module button_input #(
    parameter DEBOUNCE_CYCLES = 1000000,   // 10 ms at 100 MHz
    parameter CNT_W           = 20
)(
    input  clk,
    input  rst,              // synchronous, active high

    input  btn_up_raw,       // BTNU
    input  btn_down_raw,     // BTND
    input  btn_select_raw,   // BTNC
    input  btn_back_raw,     // BTNL

    output btn_up,           // one-clock pulse per press
    output btn_down,
    output btn_select,
    output btn_back,

    output btn_up_level,     // debounced levels, handy for LED debug
    output btn_down_level,
    output btn_select_level,
    output btn_back_level
    );

    btn_debounce_pulse #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CNT_W(CNT_W))
        u_up    (.clk(clk), .rst(rst), .btn_raw(btn_up_raw),
                 .level(btn_up_level),     .pulse(btn_up));

    btn_debounce_pulse #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CNT_W(CNT_W))
        u_down  (.clk(clk), .rst(rst), .btn_raw(btn_down_raw),
                 .level(btn_down_level),   .pulse(btn_down));

    btn_debounce_pulse #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CNT_W(CNT_W))
        u_sel   (.clk(clk), .rst(rst), .btn_raw(btn_select_raw),
                 .level(btn_select_level), .pulse(btn_select));

    btn_debounce_pulse #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CNT_W(CNT_W))
        u_back  (.clk(clk), .rst(rst), .btn_raw(btn_back_raw),
                 .level(btn_back_level),   .pulse(btn_back));

endmodule
