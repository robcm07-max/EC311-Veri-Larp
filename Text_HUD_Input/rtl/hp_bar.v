`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: hp_bar
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// One HP bar: a 1-pixel frame, a dark empty track, and a coloured fill whose
// length is  hp / hp_max  of the track.
//
// THE IMPORTANT DESIGN POINT (worth explaining in the presentation):
// the fill length needs a division, and a divider in the per-pixel path would
// have to produce an answer every single pixel clock -- far too expensive.
// So the division is done ONCE, by a small shift-and-subtract divider that
// re-runs whenever hp or hp_max changes, and its answer is kept in the
// register fill_w.  The per-pixel logic is then nothing but magnitude
// compares.  The divider takes 17 clocks, which at 100 MHz is 0.17 us --
// about 1/60000 of a frame, so the bar is never seen mid-update.
//
//   fill_w = floor( hp_clamped * W_INNER / hp_max )
//
// W_INNER is a parameter, so "hp * W_INNER" is a constant multiply that the
// synthesiser builds out of shifts and adds -- no DSP block, no multiplier.
//
// Colour thresholds (also division-free -- cross-multiplied instead):
//       hp == 0              -> COL_EMPTY (bar reads as flat)
//       2*hp >  hp_max       -> green     (above 50 %)
//       5*hp >  hp_max       -> yellow    (above 20 %, up to 50 %)
//       otherwise            -> red       (20 % or below)
//
// Edge cases handled: hp_max == 0 (no division at all, fill_w forced to 0),
// hp > hp_max (clamped), hp == hp_max (fill_w == W_INNER exactly).
//
// Outputs are one-hot-ish layer flags rather than colours, so hud_top keeps
// all the palette decisions in one place.
//////////////////////////////////////////////////////////////////////////////////

module hp_bar #(
    parameter X0      = 48,       // left edge, logical pixels
    parameter Y0      = 25,       // top edge
    parameter W       = 120,      // total width  (includes the 1 px frame)
    parameter H       = 6,        // total height (includes the 1 px frame)
    parameter HP_W    = 8         // width of hp / hp_max, matches main_fsm
)(
    input                 clk,
    input                 rst,

    input  [HP_W-1:0]     hp,
    input  [HP_W-1:0]     hp_max,

    input  [8:0]          x,      // current logical pixel
    input  [8:0]          y,

    output reg            frame_pix,   // on the 1 px border
    output reg            fill_pix,    // on the coloured part
    output reg            empty_pix,   // on the empty track
    output reg [1:0]      color_sel    // 0 green, 1 yellow, 2 red, 3 zero-HP
    );

    localparam W_INNER = W - 2;
    localparam H_INNER = H - 2;
    // enough bits for hp_max(HP_W) * W_INNER
    localparam NUM_W   = HP_W + 8;

    // ---------------------------------------------------------- clamping --
    wire [HP_W-1:0] hp_c   = (hp > hp_max) ? hp_max : hp;
    wire            no_max = (hp_max == {HP_W{1'b0}});

    // ------------------------------------------------- the slow divider ---
    // Classic restoring division: numerator is shifted into a remainder one
    // bit at a time, and the divisor is subtracted whenever it fits.
    reg  [NUM_W-1:0]  num;         // hp_c * W_INNER, latched at the start
    reg  [NUM_W-1:0]  rem;
    reg  [NUM_W-1:0]  quot;
    reg  [4:0]        bitcnt;
    reg               busy;

    reg  [HP_W-1:0]   hp_seen, max_seen;
    wire              changed = (hp_seen != hp_c) || (max_seen != hp_max);

    reg  [8:0]        fill_w;      // 0 .. W_INNER -- the answer, registered

    wire [NUM_W-1:0]  rem_shifted = (rem << 1) | {{(NUM_W-1){1'b0}},
                                                  num[NUM_W-1]};
    wire              fits = (rem_shifted >= {{8{1'b0}}, hp_max});

    // what quot becomes after the step currently being taken
    wire [NUM_W-1:0]  quot_final = (quot << 1) |
                                   {{(NUM_W-1){1'b0}}, (fits ? 1'b1 : 1'b0)};

    always @(posedge clk) begin
        if (rst) begin
            busy     <= 1'b0;
            bitcnt   <= 5'd0;
            num      <= {NUM_W{1'b0}};
            rem      <= {NUM_W{1'b0}};
            quot     <= {NUM_W{1'b0}};
            fill_w   <= 9'd0;
            hp_seen  <= {HP_W{1'b0}};
            max_seen <= {HP_W{1'b0}};
        end else if (!busy) begin
            if (changed) begin
                hp_seen  <= hp_c;
                max_seen <= hp_max;
                if (no_max) begin
                    fill_w <= 9'd0;            // never divide by zero
                end else begin
                    num    <= hp_c * W_INNER;  // constant multiply
                    rem    <= {NUM_W{1'b0}};
                    quot   <= {NUM_W{1'b0}};
                    bitcnt <= NUM_W[4:0];
                    busy   <= 1'b1;
                end
            end
        end else begin
            // one division step per clock
            if (fits) begin
                rem  <= rem_shifted - {{8{1'b0}}, hp_max};
                quot <= (quot << 1) | {{(NUM_W-1){1'b0}}, 1'b1};
            end else begin
                rem  <= rem_shifted;
                quot <= quot << 1;
            end
            num    <= num << 1;
            bitcnt <= bitcnt - 5'd1;
            if (bitcnt == 5'd1) begin
                busy <= 1'b0;
                // The quotient register has not taken its last step yet, so
                // work out what it is about to become.  Then saturate: the
                // true quotient can never exceed W_INNER, but being explicit
                // means a stray value can never overrun the track, and the
                // narrowing down to fill_w's 9 bits is deliberate rather than
                // an accidental truncation.
                fill_w <= (quot_final > W_INNER) ? W_INNER[8:0]
                                                 : quot_final[8:0];
            end
        end
    end

    // ------------------------------------------------ colour selection ----
    // All compares, no division.  2*hp and 5*hp are shifts and one add.
    wire [NUM_W-1:0] hp2 = {{(NUM_W-HP_W-1){1'b0}}, hp_c, 1'b0};             // hp*2
    wire [NUM_W-1:0] hp5 = ({{(NUM_W-HP_W-2){1'b0}}, hp_c, 2'b0})
                           + {{(NUM_W-HP_W){1'b0}}, hp_c};                   // hp*4+hp
    wire [NUM_W-1:0] mx  = {{(NUM_W-HP_W){1'b0}}, hp_max};

    always @(*) begin
        if (hp_c == {HP_W{1'b0}}) color_sel = 2'd3;      // empty
        else if (hp2 > mx)        color_sel = 2'd0;      // green,  > 50 %
        else if (hp5 > mx)        color_sel = 2'd1;      // yellow, > 20 %
        else                      color_sel = 2'd2;      // red,   <= 20 %
    end

    // --------------------------------------------- per-pixel geometry -----
    // Only magnitude compares live here.
    wire in_box   = (x >= X0) && (x < X0 + W) && (y >= Y0) && (y < Y0 + H);
    wire in_inner = (x >= X0 + 1) && (x < X0 + 1 + W_INNER) &&
                    (y >= Y0 + 1) && (y < Y0 + 1 + H_INNER);

    // Offset inside the track.  Only meaningful when in_inner is true, which
    // is exactly where it is used below, so the subtraction can never go
    // negative in practice; the explicit width keeps the intent clear.
    wire [8:0] k = x - X0[8:0] - 9'd1;  // 0 .. W_INNER-1 inside the track

    always @(*) begin
        frame_pix = in_box && !in_inner;
        fill_pix  = in_inner && (k < fill_w);
        empty_pix = in_inner && (k >= fill_w);
    end

endmodule
