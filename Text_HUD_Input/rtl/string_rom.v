`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: string_rom
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// GENERATED FILE -- produced by Text_HUD_Input/scripts/gen_messages.py.
// Edit the message table in that script and re-run it; do not hand-edit.
//
// Every fixed piece of English text used by the battle messages, stored once
// and shared between messages.  Returns one character at a time plus the
// length of the string, exactly like name_rom / move_name_rom, so
// hud_composer can treat all three the same way.
//
// Purely combinational, and read only by the composer (never per pixel).
//////////////////////////////////////////////////////////////////////////////////

module string_rom(
    input      [4:0] id,       // literal string id
    input      [3:0] idx,      // character index
    output reg [7:0] ch,       // ASCII (space past the end)
    output reg [3:0] len       // length in characters
    );

    localparam MAX_LEN = 12;

    always @(*) begin
        ch  = 8'h20;
        len = 4'd0;
        case (id)
            5'd0 : begin len = 4'd0; case (idx)
                default: ch = 8'h20;
            endcase end   // ""
            5'd1 : begin len = 4'd12; case (idx)
                4'd0 : ch = 8'h50;
                4'd1 : ch = 8'h72;
                4'd2 : ch = 8'h65;
                4'd3 : ch = 8'h73;
                4'd4 : ch = 8'h73;
                4'd5 : ch = 8'h20;
                4'd6 : ch = 8'h53;
                4'd7 : ch = 8'h45;
                4'd8 : ch = 8'h4C;
                4'd9 : ch = 8'h45;
                4'd10: ch = 8'h43;
                4'd11: ch = 8'h54;
                default: ch = 8'h20;
            endcase end   // "Press SELECT"
            5'd2 : begin len = 4'd8; case (idx)
                4'd0 : ch = 8'h74;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h20;
                4'd3 : ch = 8'h73;
                4'd4 : ch = 8'h74;
                4'd5 : ch = 8'h61;
                4'd6 : ch = 8'h72;
                4'd7 : ch = 8'h74;
                default: ch = 8'h20;
            endcase end   // "to start"
            5'd3 : begin len = 4'd9; case (idx)
                4'd0 : ch = 8'h46;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h65;
                4'd3 : ch = 8'h20;
                4'd4 : ch = 8'h73;
                4'd5 : ch = 8'h65;
                4'd6 : ch = 8'h6E;
                4'd7 : ch = 8'h64;
                4'd8 : ch = 8'h73;
                default: ch = 8'h20;
            endcase end   // "Foe sends"
            5'd4 : begin len = 4'd3; case (idx)
                4'd0 : ch = 8'h6F;
                4'd1 : ch = 8'h75;
                4'd2 : ch = 8'h74;
                default: ch = 8'h20;
            endcase end   // "out"
            5'd5 : begin len = 4'd1; case (idx)
                4'd0 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "!"
            5'd6 : begin len = 4'd3; case (idx)
                4'd0 : ch = 8'h47;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "Go!"
            5'd7 : begin len = 4'd9; case (idx)
                4'd0 : ch = 8'h57;
                4'd1 : ch = 8'h68;
                4'd2 : ch = 8'h61;
                4'd3 : ch = 8'h74;
                4'd4 : ch = 8'h20;
                4'd5 : ch = 8'h77;
                4'd6 : ch = 8'h69;
                4'd7 : ch = 8'h6C;
                4'd8 : ch = 8'h6C;
                default: ch = 8'h20;
            endcase end   // "What will"
            5'd8 : begin len = 4'd3; case (idx)
                4'd0 : ch = 8'h64;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h3F;
                default: ch = 8'h20;
            endcase end   // "do?"
            5'd9 : begin len = 4'd4; case (idx)
                4'd0 : ch = 8'h75;
                4'd1 : ch = 8'h73;
                4'd2 : ch = 8'h65;
                4'd3 : ch = 8'h64;
                default: ch = 8'h20;
            endcase end   // "used"
            5'd10: begin len = 4'd3; case (idx)
                4'd0 : ch = 8'h46;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h65;
                default: ch = 8'h20;
            endcase end   // "Foe"
            5'd11: begin len = 4'd9; case (idx)
                4'd0 : ch = 8'h27;
                4'd1 : ch = 8'h73;
                4'd2 : ch = 8'h20;
                4'd3 : ch = 8'h61;
                4'd4 : ch = 8'h74;
                4'd5 : ch = 8'h74;
                4'd6 : ch = 8'h61;
                4'd7 : ch = 8'h63;
                4'd8 : ch = 8'h6B;
                default: ch = 8'h20;
            endcase end   // "'s attack"
            5'd12: begin len = 4'd7; case (idx)
                4'd0 : ch = 8'h6D;
                4'd1 : ch = 8'h69;
                4'd2 : ch = 8'h73;
                4'd3 : ch = 8'h73;
                4'd4 : ch = 8'h65;
                4'd5 : ch = 8'h64;
                4'd6 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "missed!"
            5'd13: begin len = 4'd9; case (idx)
                4'd0 : ch = 8'h27;
                4'd1 : ch = 8'h73;
                4'd2 : ch = 8'h20;
                4'd3 : ch = 8'h41;
                4'd4 : ch = 8'h74;
                4'd5 : ch = 8'h74;
                4'd6 : ch = 8'h61;
                4'd7 : ch = 8'h63;
                4'd8 : ch = 8'h6B;
                default: ch = 8'h20;
            endcase end   // "'s Attack"
            5'd14: begin len = 4'd5; case (idx)
                4'd0 : ch = 8'h72;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h73;
                4'd3 : ch = 8'h65;
                4'd4 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "rose!"
            5'd15: begin len = 4'd12; case (idx)
                4'd0 : ch = 8'h27;
                4'd1 : ch = 8'h73;
                4'd2 : ch = 8'h20;
                4'd3 : ch = 8'h41;
                4'd4 : ch = 8'h74;
                4'd5 : ch = 8'h74;
                4'd6 : ch = 8'h61;
                4'd7 : ch = 8'h63;
                4'd8 : ch = 8'h6B;
                4'd9 : ch = 8'h20;
                4'd10: ch = 8'h69;
                4'd11: ch = 8'h73;
                default: ch = 8'h20;
            endcase end   // "'s Attack is"
            5'd16: begin len = 4'd6; case (idx)
                4'd0 : ch = 8'h6D;
                4'd1 : ch = 8'h61;
                4'd2 : ch = 8'h78;
                4'd3 : ch = 8'h65;
                4'd4 : ch = 8'h64;
                4'd5 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "maxed!"
            5'd17: begin len = 4'd8; case (idx)
                4'd0 : ch = 8'h66;
                4'd1 : ch = 8'h61;
                4'd2 : ch = 8'h69;
                4'd3 : ch = 8'h6E;
                4'd4 : ch = 8'h74;
                4'd5 : ch = 8'h65;
                4'd6 : ch = 8'h64;
                4'd7 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "fainted!"
            5'd18: begin len = 4'd11; case (idx)
                4'd0 : ch = 8'h59;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h75;
                4'd3 : ch = 8'h20;
                4'd4 : ch = 8'h77;
                4'd5 : ch = 8'h6F;
                4'd6 : ch = 8'h6E;
                4'd7 : ch = 8'h20;
                4'd8 : ch = 8'h74;
                4'd9 : ch = 8'h68;
                4'd10: ch = 8'h65;
                default: ch = 8'h20;
            endcase end   // "You won the"
            5'd19: begin len = 4'd7; case (idx)
                4'd0 : ch = 8'h62;
                4'd1 : ch = 8'h61;
                4'd2 : ch = 8'h74;
                4'd3 : ch = 8'h74;
                4'd4 : ch = 8'h6C;
                4'd5 : ch = 8'h65;
                4'd6 : ch = 8'h21;
                default: ch = 8'h20;
            endcase end   // "battle!"
            5'd20: begin len = 4'd12; case (idx)
                4'd0 : ch = 8'h59;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h75;
                4'd3 : ch = 8'h20;
                4'd4 : ch = 8'h6C;
                4'd5 : ch = 8'h6F;
                4'd6 : ch = 8'h73;
                4'd7 : ch = 8'h74;
                4'd8 : ch = 8'h20;
                4'd9 : ch = 8'h74;
                4'd10: ch = 8'h68;
                4'd11: ch = 8'h65;
                default: ch = 8'h20;
            endcase end   // "You lost the"
            5'd21: begin len = 4'd9; case (idx)
                4'd0 : ch = 8'h62;
                4'd1 : ch = 8'h61;
                4'd2 : ch = 8'h74;
                4'd3 : ch = 8'h74;
                4'd4 : ch = 8'h6C;
                4'd5 : ch = 8'h65;
                4'd6 : ch = 8'h2E;
                4'd7 : ch = 8'h2E;
                4'd8 : ch = 8'h2E;
                default: ch = 8'h20;
            endcase end   // "battle..."
            5'd22: begin len = 4'd7; case (idx)
                4'd0 : ch = 8'h74;
                4'd1 : ch = 8'h6F;
                4'd2 : ch = 8'h20;
                4'd3 : ch = 8'h70;
                4'd4 : ch = 8'h6C;
                4'd5 : ch = 8'h61;
                4'd6 : ch = 8'h79;
                default: ch = 8'h20;
            endcase end   // "to play"
            5'd23: begin len = 4'd5; case (idx)
                4'd0 : ch = 8'h61;
                4'd1 : ch = 8'h67;
                4'd2 : ch = 8'h61;
                4'd3 : ch = 8'h69;
                4'd4 : ch = 8'h6E;
                default: ch = 8'h20;
            endcase end   // "again"
            5'd24: begin len = 4'd3; case (idx)
                4'd0 : ch = 8'h2E;
                4'd1 : ch = 8'h2E;
                4'd2 : ch = 8'h2E;
                default: ch = 8'h20;
            endcase end   // "..."
            default: begin ch = 8'h20; len = 4'd0; end
        endcase
    end

endmodule
