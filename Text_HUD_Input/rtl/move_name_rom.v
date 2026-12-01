`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: move_name_rom
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// GENERATED FILE -- produced by Text_HUD_Input/scripts/gen_name_roms.py from
// csv_stuff/.  Re-run the script after editing the CSVs; do not hand-edit.
//
// Returns one ASCII character of a global move id 0..23 = creature*4 + slot at a time, plus the length of
// that name so the HUD text composer knows where the word ends.
//
// Purely combinational: it is a small LUT, read once per character by the
// composer FSM (never in the per-pixel path).
//////////////////////////////////////////////////////////////////////////////////

module move_name_rom(
    input      [4:0] id,      // global move id 0..23 = creature*4 + slot
    input      [3:0] idx,     // character index, 0 = first letter
    output reg [7:0]  ch,      // ASCII character ('  ' past the end of the name)
    output reg [3:0] len      // number of characters in this name
    );

    localparam MAX_LEN = 12;

    always @(*) begin
        ch  = 8'h20;                 // space = safe default
        len = 4'd0;
        case (id)
            5'd0: begin len = 4'd4; case (idx)
                4'd0: ch = 8'h4C;  // 'L'
                4'd1: ch = 8'h69;  // 'i'
                4'd2: ch = 8'h63;  // 'c'
                4'd3: ch = 8'h6B;  // 'k'
                default: ch = 8'h20;
            endcase end   // "Lick"
            5'd1: begin len = 4'd11; case (idx)
                4'd0: ch = 8'h53;  // 'S'
                4'd1: ch = 8'h68;  // 'h'
                4'd2: ch = 8'h61;  // 'a'
                4'd3: ch = 8'h64;  // 'd'
                4'd4: ch = 8'h6F;  // 'o'
                4'd5: ch = 8'h77;  // 'w'
                4'd6: ch = 8'h20;  // ' '
                4'd7: ch = 8'h42;  // 'B'
                4'd8: ch = 8'h61;  // 'a'
                4'd9: ch = 8'h6C;  // 'l'
                4'd10: ch = 8'h6C;  // 'l'
                default: ch = 8'h20;
            endcase end   // "Shadow Ball"
            5'd2: begin len = 4'd11; case (idx)
                4'd0: ch = 8'h44;  // 'D'
                4'd1: ch = 8'h72;  // 'r'
                4'd2: ch = 8'h65;  // 'e'
                4'd3: ch = 8'h61;  // 'a'
                4'd4: ch = 8'h6D;  // 'm'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h45;  // 'E'
                4'd7: ch = 8'h61;  // 'a'
                4'd8: ch = 8'h74;  // 't'
                4'd9: ch = 8'h65;  // 'e'
                4'd10: ch = 8'h72;  // 'r'
                default: ch = 8'h20;
            endcase end   // "Dream Eater"
            5'd3: begin len = 4'd10; case (idx)
                4'd0: ch = 8'h4E;  // 'N'
                4'd1: ch = 8'h61;  // 'a'
                4'd2: ch = 8'h73;  // 's'
                4'd3: ch = 8'h74;  // 't'
                4'd4: ch = 8'h79;  // 'y'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h50;  // 'P'
                4'd7: ch = 8'h6C;  // 'l'
                4'd8: ch = 8'h6F;  // 'o'
                4'd9: ch = 8'h74;  // 't'
                default: ch = 8'h20;
            endcase end   // "Nasty Plot"
            5'd4: begin len = 4'd4; case (idx)
                4'd0: ch = 8'h4C;  // 'L'
                4'd1: ch = 8'h69;  // 'i'
                4'd2: ch = 8'h63;  // 'c'
                4'd3: ch = 8'h6B;  // 'k'
                default: ch = 8'h20;
            endcase end   // "Lick"
            5'd5: begin len = 4'd5; case (idx)
                4'd0: ch = 8'h53;  // 'S'
                4'd1: ch = 8'h74;  // 't'
                4'd2: ch = 8'h6F;  // 'o'
                4'd3: ch = 8'h6D;  // 'm'
                4'd4: ch = 8'h70;  // 'p'
                default: ch = 8'h20;
            endcase end   // "Stomp"
            5'd6: begin len = 4'd10; case (idx)
                4'd0: ch = 8'h50;  // 'P'
                4'd1: ch = 8'h6F;  // 'o'
                4'd2: ch = 8'h77;  // 'w'
                4'd3: ch = 8'h65;  // 'e'
                4'd4: ch = 8'h72;  // 'r'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h57;  // 'W'
                4'd7: ch = 8'h68;  // 'h'
                4'd8: ch = 8'h69;  // 'i'
                4'd9: ch = 8'h70;  // 'p'
                default: ch = 8'h20;
            endcase end   // "Power Whip"
            5'd7: begin len = 4'd4; case (idx)
                4'd0: ch = 8'h48;  // 'H'
                4'd1: ch = 8'h6F;  // 'o'
                4'd2: ch = 8'h77;  // 'w'
                4'd3: ch = 8'h6C;  // 'l'
                default: ch = 8'h20;
            endcase end   // "Howl"
            5'd8: begin len = 4'd6; case (idx)
                4'd0: ch = 8'h54;  // 'T'
                4'd1: ch = 8'h61;  // 'a'
                4'd2: ch = 8'h63;  // 'c'
                4'd3: ch = 8'h6B;  // 'k'
                4'd4: ch = 8'h6C;  // 'l'
                4'd5: ch = 8'h65;  // 'e'
                default: ch = 8'h20;
            endcase end   // "Tackle"
            5'd9: begin len = 4'd9; case (idx)
                4'd0: ch = 8'h42;  // 'B'
                4'd1: ch = 8'h6F;  // 'o'
                4'd2: ch = 8'h64;  // 'd'
                4'd3: ch = 8'h79;  // 'y'
                4'd4: ch = 8'h20;  // ' '
                4'd5: ch = 8'h53;  // 'S'
                4'd6: ch = 8'h6C;  // 'l'
                4'd7: ch = 8'h61;  // 'a'
                4'd8: ch = 8'h6D;  // 'm'
                default: ch = 8'h20;
            endcase end   // "Body Slam"
            5'd10: begin len = 4'd10; case (idx)
                4'd0: ch = 8'h48;  // 'H'
                4'd1: ch = 8'h79;  // 'y'
                4'd2: ch = 8'h70;  // 'p'
                4'd3: ch = 8'h65;  // 'e'
                4'd4: ch = 8'h72;  // 'r'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h42;  // 'B'
                4'd7: ch = 8'h65;  // 'e'
                4'd8: ch = 8'h61;  // 'a'
                4'd9: ch = 8'h6D;  // 'm'
                default: ch = 8'h20;
            endcase end   // "Hyper Beam"
            5'd11: begin len = 4'd10; case (idx)
                4'd0: ch = 8'h42;  // 'B'
                4'd1: ch = 8'h65;  // 'e'
                4'd2: ch = 8'h6C;  // 'l'
                4'd3: ch = 8'h6C;  // 'l'
                4'd4: ch = 8'h79;  // 'y'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h44;  // 'D'
                4'd7: ch = 8'h72;  // 'r'
                4'd8: ch = 8'h75;  // 'u'
                4'd9: ch = 8'h6D;  // 'm'
                default: ch = 8'h20;
            endcase end   // "Belly Drum"
            5'd12: begin len = 4'd12; case (idx)
                4'd0: ch = 8'h51;  // 'Q'
                4'd1: ch = 8'h75;  // 'u'
                4'd2: ch = 8'h69;  // 'i'
                4'd3: ch = 8'h63;  // 'c'
                4'd4: ch = 8'h6B;  // 'k'
                4'd5: ch = 8'h20;  // ' '
                4'd6: ch = 8'h41;  // 'A'
                4'd7: ch = 8'h74;  // 't'
                4'd8: ch = 8'h74;  // 't'
                4'd9: ch = 8'h61;  // 'a'
                4'd10: ch = 8'h63;  // 'c'
                4'd11: ch = 8'h6B;  // 'k'
                default: ch = 8'h20;
            endcase end   // "Quick Attack"
            5'd13: begin len = 4'd11; case (idx)
                4'd0: ch = 8'h54;  // 'T'
                4'd1: ch = 8'h68;  // 'h'
                4'd2: ch = 8'h75;  // 'u'
                4'd3: ch = 8'h6E;  // 'n'
                4'd4: ch = 8'h64;  // 'd'
                4'd5: ch = 8'h65;  // 'e'
                4'd6: ch = 8'h72;  // 'r'
                4'd7: ch = 8'h62;  // 'b'
                4'd8: ch = 8'h6F;  // 'o'
                4'd9: ch = 8'h6C;  // 'l'
                4'd10: ch = 8'h74;  // 't'
                default: ch = 8'h20;
            endcase end   // "Thunderbolt"
            5'd14: begin len = 4'd7; case (idx)
                4'd0: ch = 8'h54;  // 'T'
                4'd1: ch = 8'h68;  // 'h'
                4'd2: ch = 8'h75;  // 'u'
                4'd3: ch = 8'h6E;  // 'n'
                4'd4: ch = 8'h64;  // 'd'
                4'd5: ch = 8'h65;  // 'e'
                4'd6: ch = 8'h72;  // 'r'
                default: ch = 8'h20;
            endcase end   // "Thunder"
            5'd15: begin len = 4'd7; case (idx)
                4'd0: ch = 8'h57;  // 'W'
                4'd1: ch = 8'h6F;  // 'o'
                4'd2: ch = 8'h72;  // 'r'
                4'd3: ch = 8'h6B;  // 'k'
                4'd4: ch = 8'h20;  // ' '
                4'd5: ch = 8'h55;  // 'U'
                4'd6: ch = 8'h70;  // 'p'
                default: ch = 8'h20;
            endcase end   // "Work Up"
            5'd16: begin len = 4'd7; case (idx)
                4'd0: ch = 8'h43;  // 'C'
                4'd1: ch = 8'h6F;  // 'o'
                4'd2: ch = 8'h75;  // 'u'
                4'd3: ch = 8'h6E;  // 'n'
                4'd4: ch = 8'h74;  // 't'
                4'd5: ch = 8'h65;  // 'e'
                4'd6: ch = 8'h72;  // 'r'
                default: ch = 8'h20;
            endcase end   // "Counter"
            5'd17: begin len = 4'd11; case (idx)
                4'd0: ch = 8'h4D;  // 'M'
                4'd1: ch = 8'h69;  // 'i'
                4'd2: ch = 8'h72;  // 'r'
                4'd3: ch = 8'h72;  // 'r'
                4'd4: ch = 8'h6F;  // 'o'
                4'd5: ch = 8'h72;  // 'r'
                4'd6: ch = 8'h20;  // ' '
                4'd7: ch = 8'h43;  // 'C'
                4'd8: ch = 8'h6F;  // 'o'
                4'd9: ch = 8'h61;  // 'a'
                4'd10: ch = 8'h74;  // 't'
                default: ch = 8'h20;
            endcase end   // "Mirror Coat"
            5'd18: begin len = 4'd12; case (idx)
                4'd0: ch = 8'h44;  // 'D'
                4'd1: ch = 8'h65;  // 'e'
                4'd2: ch = 8'h73;  // 's'
                4'd3: ch = 8'h74;  // 't'
                4'd4: ch = 8'h69;  // 'i'
                4'd5: ch = 8'h6E;  // 'n'
                4'd6: ch = 8'h79;  // 'y'
                4'd7: ch = 8'h20;  // ' '
                4'd8: ch = 8'h42;  // 'B'
                4'd9: ch = 8'h6F;  // 'o'
                4'd10: ch = 8'h6E;  // 'n'
                4'd11: ch = 8'h64;  // 'd'
                default: ch = 8'h20;
            endcase end   // "Destiny Bond"
            5'd19: begin len = 4'd8; case (idx)
                4'd0: ch = 8'h4D;  // 'M'
                4'd1: ch = 8'h65;  // 'e'
                4'd2: ch = 8'h64;  // 'd'
                4'd3: ch = 8'h69;  // 'i'
                4'd4: ch = 8'h74;  // 't'
                4'd5: ch = 8'h61;  // 'a'
                4'd6: ch = 8'h74;  // 't'
                4'd7: ch = 8'h65;  // 'e'
                default: ch = 8'h20;
            endcase end   // "Meditate"
            5'd20: begin len = 4'd6; case (idx)
                4'd0: ch = 8'h54;  // 'T'
                4'd1: ch = 8'h61;  // 'a'
                4'd2: ch = 8'h63;  // 'c'
                4'd3: ch = 8'h6B;  // 'k'
                4'd4: ch = 8'h6C;  // 'l'
                4'd5: ch = 8'h65;  // 'e'
                default: ch = 8'h20;
            endcase end   // "Tackle"
            5'd21: begin len = 4'd8; case (idx)
                4'd0: ch = 8'h42;  // 'B'
                4'd1: ch = 8'h75;  // 'u'
                4'd2: ch = 8'h67;  // 'g'
                4'd3: ch = 8'h20;  // ' '
                4'd4: ch = 8'h42;  // 'B'
                4'd5: ch = 8'h69;  // 'i'
                4'd6: ch = 8'h74;  // 't'
                4'd7: ch = 8'h65;  // 'e'
                default: ch = 8'h20;
            endcase end   // "Bug Bite"
            5'd22: begin len = 4'd12; case (idx)
                4'd0: ch = 8'h53;  // 'S'
                4'd1: ch = 8'h74;  // 't'
                4'd2: ch = 8'h72;  // 'r'
                4'd3: ch = 8'h75;  // 'u'
                4'd4: ch = 8'h67;  // 'g'
                4'd5: ch = 8'h67;  // 'g'
                4'd6: ch = 8'h6C;  // 'l'
                4'd7: ch = 8'h65;  // 'e'
                4'd8: ch = 8'h20;  // ' '
                4'd9: ch = 8'h42;  // 'B'
                4'd10: ch = 8'h75;  // 'u'
                4'd11: ch = 8'h67;  // 'g'
                default: ch = 8'h20;
            endcase end   // "Struggle Bug"
            5'd23: begin len = 4'd7; case (idx)
                4'd0: ch = 8'h53;  // 'S'
                4'd1: ch = 8'h68;  // 'h'
                4'd2: ch = 8'h61;  // 'a'
                4'd3: ch = 8'h72;  // 'r'
                4'd4: ch = 8'h70;  // 'p'
                4'd5: ch = 8'h65;  // 'e'
                4'd6: ch = 8'h6E;  // 'n'
                default: ch = 8'h20;
            endcase end   // "Sharpen"
            default: begin ch = 8'h20; len = 4'd0; end
        endcase
    end

endmodule
