`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: hp_numbers
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Turns a pair of HP values into the characters "23/40", "7/255", "0/150" ...
//
// Interface is deliberately the same shape as creature_name_rom / move_name_rom /
// string_rom -- "give me character idx, and tell me how long the whole thing
// is" -- so hud_composer can write HP numbers with exactly the same inner loop
// it uses for names.  Nothing here touches the per-pixel path, and the font
// rendering itself is done once, by text_renderer, for everything on screen.
//
// Behaviour:
//   * leading zeros are suppressed:  23 prints as "23", not "023"
//   * zero prints as a single "0"
//   * current HP above max HP is clamped to max (defensive -- the FSM should
//     never do that, but a HUD must not draw nonsense if it happens)
//   * hp_max == 0 is safe: nothing divides here, so it simply prints "0/0"
//
// Longest possible result is "255/255" = 7 characters.
//////////////////////////////////////////////////////////////////////////////////

module hp_numbers #(
    parameter HP_W = 8                    // matches main_fsm's p_hp / e_hp
)(
    input      [HP_W-1:0] hp,
    input      [HP_W-1:0] hp_max,
    input      [2:0]      idx,            // character index, 0 = first
    output reg [7:0]      ch,             // ASCII
    output reg [3:0]      len             // total characters, 1 .. 7
    );

    // ---- clamp, then convert both numbers to BCD -------------------------
    wire [HP_W-1:0] hp_c = (hp > hp_max) ? hp_max : hp;

    wire [11:0] cur_bcd, max_bcd;
    binary_to_decimal #(.IN_W(HP_W), .DIGITS(3))
        u_cur (.bin(hp_c),   .bcd(cur_bcd));
    binary_to_decimal #(.IN_W(HP_W), .DIGITS(3))
        u_max (.bin(hp_max), .bcd(max_bcd));

    // ---- how many digits does each number need? --------------------------
    // (always at least one, so that 0 prints as "0")
    wire [1:0] cur_n = (cur_bcd[11:8] != 4'd0) ? 2'd3 :
                       (cur_bcd[7:4]  != 4'd0) ? 2'd2 : 2'd1;
    wire [1:0] max_n = (max_bcd[11:8] != 4'd0) ? 2'd3 :
                       (max_bcd[7:4]  != 4'd0) ? 2'd2 : 2'd1;

    always @(*)
        len = {2'b0, cur_n} + 4'd1 + {2'b0, max_n};       // digits + '/' + digits

    // ---- which character is at index idx? --------------------------------
    // Digit "position" counts from the left of the printed number, so the
    // nibble we want is  n - 1 - position  (nibble 0 being the units).
    reg [2:0] pos;
    reg [3:0] nib;

    always @(*) begin
        pos = 3'd0;
        nib = 4'd0;
        if (idx < {1'b0, cur_n}) begin
            // inside the current-HP digits
            pos = idx;
            nib = cur_bcd[4*({1'b0, cur_n} - 3'd1 - pos) +: 4];
            ch  = 8'h30 + {4'b0, nib};                   // '0' + digit
        end else if (idx == {1'b0, cur_n}) begin
            ch  = 8'h2F;                                 // '/'
        end else if ({1'b0, idx} < len) begin
            pos = idx - {1'b0, cur_n} - 3'd1;
            nib = max_bcd[4*({1'b0, max_n} - 3'd1 - pos) +: 4];
            ch  = 8'h30 + {4'b0, nib};
        end else begin
            ch  = 8'h20;                                 // past the end: space
        end
    end

endmodule
