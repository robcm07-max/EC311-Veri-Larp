`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: string_renderer
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Draws ONE fixed string at a fixed character position, straight in the pixel
// path, with no text buffer behind it.
//
// This is the simple building block asked for in the Phase 1 spec ("render a
// single character / a fixed string / several strings at different positions"):
// instantiate it once per label and OR the "pix" outputs together.  The HUD
// proper uses the text_buffer route instead, because that is what makes
// variable-length composed messages affordable -- but this module is what the
// HELLO WORLD demo and any static label can use.
//
// The string is a parameter, so it costs no memory: the synthesiser folds it
// into the character-select mux.
//
// Latency is 2 pixel clocks, matching text_renderer exactly, so the two can be
// mixed in_str one compositor without re-aligning anything.
//////////////////////////////////////////////////////////////////////////////////

module string_renderer #(
    parameter MAXLEN = 32,                          // parameter capacity
    parameter LEN    = 11,                          // characters actually used
    parameter [8*32-1:0] TEXT = "HELLO WORLD",      // left-justified ASCII
    parameter COL0   = 0,                           // character column of TEXT[0]
    parameter ROW0   = 0                            // character row
)(
    input            clk,
    input      [8:0] x,              // logical pixel, cycle 0
    input      [8:0] y,
    output reg       pix,            // cycle 2: 1 = inked pixel of this string
    output reg       hit             // cycle 2: 1 = in_str the string's cells
    );

    // ---- cycle 0: are we in_str this string's row of cells? --------------
    wire [5:0] col = x[8:3];
    wire [4:0] row = y[7:3];

    wire on_row  = (row == ROW0);
    wire on_cols = (col >= COL0) && (col < (COL0 + LEN));
    wire in_str  = on_row && on_cols;

    // clamped so the part-select below can never run off the parameter
    wire [5:0] idx = in_str ? (col - COL0) : 6'd0;

    // A Verilog string literal is RIGHT-justified when it is assigned into a
    // wider parameter, so the last character of the string sits in byte 0 and
    // character i sits at byte offset (LEN-1-i).  Indexing off LEN rather than
    // off MAXLEN is what makes that correct for any MAXLEN >= LEN.
    reg [7:0] ch;
    always @(*)
        ch = TEXT[(LEN-1-idx)*8 +: 8];

    // ---- cycle 1: feed the font ROM --------------------------------------
    reg [7:0] ch_1;
    reg [2:0] yf_1, xf_1;
    reg       in_str_1;

    always @(posedge clk) begin
        ch_1     <= in_str ? ch : 8'h20;
        yf_1     <= y[2:0];
        xf_1     <= x[2:0];
        in_str_1 <= in_str;
    end

    wire [7:0] font_row;
    font_rom u_font (
        .clk       (clk),
        .char_code (ch_1[6:0]),
        .row       (yf_1),
        .row_bits  (font_row));

    // ---- cycle 2: select the pixel ---------------------------------------
    reg [2:0] xf_2;
    always @(posedge clk) begin
        xf_2 <= xf_1;
        hit  <= in_str_1;
    end

    always @(*)
        pix = hit & font_row[3'd7 - xf_2];

endmodule
