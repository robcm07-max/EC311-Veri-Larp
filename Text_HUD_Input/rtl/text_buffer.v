`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: text_buffer
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// 40 x 30 character RAM -- the "screen" the HUD writes text into.
//
// The logical game resolution is 320 x 240, and the font cell is 8 x 8, so the
// screen is exactly 40 columns by 30 rows = 1200 characters.  That is one
// Xilinx 18 kb block RAM, which is why the HUD costs almost no logic: the
// expensive variable-length string work happens ONCE per repaint on the write
// port, and the per-pixel path is a single RAM read.
//
// Simple dual port, one clock:
//      write port -- driven by hud_composer (the "painter")
//      read  port -- driven by text_renderer (the VGA pixel path)
// Both ports are on the system clock, so there is no clock-domain crossing.
//
// Address map:  addr = row * COLS + col
//////////////////////////////////////////////////////////////////////////////////

module text_buffer #(
    parameter COLS = 40,
    parameter ROWS = 30,
    parameter AW   = 11                 // ceil(log2(40*30)) = 11
)(
    input                   clk,

    input                   we,         // write enable
    input      [AW-1:0]     waddr,
    input      [7:0]        wdata,

    input      [AW-1:0]     raddr,
    output reg [7:0]        rdata        // valid one clock after raddr
    );

    reg [7:0] mem [0:COLS*ROWS-1];

    // Power-on contents: all spaces.  Vivado turns this into the BRAM INIT
    // strings, so the screen is blank rather than random before the first
    // repaint finishes.
    integer i;
    initial begin
        for (i = 0; i < COLS*ROWS; i = i + 1)
            mem[i] = 8'h20;
    end

    always @(posedge clk)
        if (we)
            mem[waddr] <= wdata;

    always @(posedge clk)
        rdata <= mem[raddr];

endmodule
