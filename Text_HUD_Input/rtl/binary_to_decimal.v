`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: binary_to_decimal
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Binary to packed BCD by the double-dabble ("shift and add 3") algorithm.
//
// Why double dabble and not a divider: dividing by 10 in hardware is
// expensive, but double dabble is just shifts, compares against 5 and adds of
// 3 -- a handful of LUTs.  The loop below is a Verilog "for" inside an
// always @(*) block, which the synthesiser UNROLLS into pure combinational
// logic (it is not a hardware loop and costs no clock cycles).
//
// How it works, for 8 bits -> 3 BCD digits:
//   start with an empty 12-bit BCD register
//   repeat 8 times, taking the binary bits from the most significant down:
//       - any BCD digit that is 5 or more gets 3 added to it
//         (so that the next shift carries it correctly into the next digit)
//       - shift the whole BCD register left by one
//       - shift the next binary bit into the bottom
//
// hp values in this project are 8 bits (see FSM_Verilog/stats_rom.v: the
// largest max-HP is 255), so IN_W = 8 and DIGITS = 3 covers 0 .. 255.
//////////////////////////////////////////////////////////////////////////////////

module binary_to_decimal #(
    parameter IN_W   = 8,
    parameter DIGITS = 3
)(
    input  [IN_W-1:0]        bin,
    output reg [4*DIGITS-1:0] bcd      // digit 0 (units) in bits [3:0]
    );

    integer i, j;
    reg [4*DIGITS-1:0] shifted;

    always @(*) begin
        shifted = {(4*DIGITS){1'b0}};
        for (i = IN_W - 1; i >= 0; i = i - 1) begin
            // "add 3 to every digit that is 5 or more"
            for (j = 0; j < DIGITS; j = j + 1)
                if (shifted[4*j +: 4] >= 4'd5)
                    shifted[4*j +: 4] = shifted[4*j +: 4] + 4'd3;
            // shift left and bring in the next binary bit
            shifted = shifted << 1;
            shifted[0] = bin[i];
        end
        bcd = shifted;
    end

endmodule
