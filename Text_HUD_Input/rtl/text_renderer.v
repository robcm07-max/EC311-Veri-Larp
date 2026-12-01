`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: text_renderer
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// The per-pixel text path: "does the pixel the VGA scan is on right now sit on
// an inked part of a character?"
//
// It is a two-stage pipeline because both memories have registered outputs:
//
//   cycle 0   char_col / char_row are presented to text_buffer
//   cycle 1   text_buffer returns char_code; it plus the delayed row-within-
//             cell address go to font_rom
//   cycle 2   font_rom returns the 8 pixels of that row; the delayed
//             column-within-cell selects the one we want  ->  text_pix
//
// LATENCY is therefore 2 pixel clocks.  Rather than make the rest of the
// graphics pipeline guess, the module also outputs x_dly / y_dly: the
// coordinates that text_pix actually belongs to.  Person 2's compositor only
// has to delay the background and sprite layers by the same two pixels (or
// feed this block coordinates two pixels ahead).
//
// Coordinates are LOGICAL game pixels (0..319, 0..239), not physical VGA
// pixels.  At 640x480 each logical pixel is a 2x2 block, so the compositor
// drops the low bit of the physical counters before handing them over.
//////////////////////////////////////////////////////////////////////////////////

module text_renderer #(
    parameter COLS   = 40,
    parameter ROWS   = 30,
    parameter AW     = 11,
    parameter H_PIX  = 320,
    parameter V_PIX  = 240
)(
    input             clk,

    // ---- current logical pixel (cycle 0) ---------------------------------
    input      [8:0]  x,
    input      [8:0]  y,

    // ---- text_buffer read port ------------------------------------------
    output     [AW-1:0] char_addr,       // cycle 0
    input      [7:0]    char_code,       // cycle 1

    // ---- result (cycle 2) ------------------------------------------------
    output reg        text_pix,          // 1 = this pixel is inked
    output reg [8:0]  x_dly,             // coordinates text_pix belongs to
    output reg [8:0]  y_dly,
    output reg        in_range           // inside the 320x240 character grid
    );

    // ---- cycle 0: which character cell, and where inside it --------------
    wire [5:0] char_col = x[8:3];        // x / 8
    wire [4:0] char_row = y[7:3];        // y / 8
    wire       on_screen = (x < H_PIX) && (y < V_PIX);

    // addr = row*COLS + col.  COLS is 40 = 32 + 8, so this is two shifts and
    // an add -- no multiplier.
    assign char_addr = {{(AW-11){1'b0}},
                        ({6'b0, char_row} << 5) + ({6'b0, char_row} << 3)}
                       + {{(AW-6){1'b0}}, char_col};

    // ---- cycle 1: delayed fractional address -----------------------------
    reg [2:0] yf_1;
    reg [2:0] xf_1;
    reg [8:0] x_1, y_1;
    reg       ok_1;

    always @(posedge clk) begin
        yf_1 <= y[2:0];
        xf_1 <= x[2:0];
        x_1  <= x;
        y_1  <= y;
        ok_1 <= on_screen;
    end

    // font_rom is addressed with the cycle-1 character code and row, and
    // returns its data on cycle 2.
    wire [7:0] font_row;
    font_rom u_font (
        .clk       (clk),
        .char_code (char_code[6:0]),     // bit 7 ignored: ROM holds 128 glyphs
        .row       (yf_1),
        .row_bits  (font_row));

    // ---- cycle 2: pick the pixel out of the font row ---------------------
    reg [2:0] xf_2;
    reg       ok_2;

    always @(posedge clk) begin
        xf_2     <= xf_1;
        ok_2     <= ok_1;
        x_dly    <= x_1;
        y_dly    <= y_1;
        in_range <= ok_1;
    end

    // bit 7 of the font row is the leftmost pixel of the cell
    always @(*)
        text_pix = ok_2 & font_row[3'd7 - xf_2];

endmodule
