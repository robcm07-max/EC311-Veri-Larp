`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_hp_numbers
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for binary_to_decimal and hp_numbers.
//
// Checks every one of the 256 possible HP values through the double-dabble
// converter, then checks that hp_numbers prints "cur/max" correctly for the
// cases named in the spec (0, 1, 9, 10, 23, 40, 99, 100, 255) plus the real
// max-HP values out of FSM_Verilog/stats_rom.v, plus clamping and zero-max.
//////////////////////////////////////////////////////////////////////////////////

module tb_hp_numbers;

    integer errors = 0;

    // ------------------------------------------------- binary_to_decimal --
    reg  [7:0]  bin;
    wire [11:0] bcd;
    binary_to_decimal #(.IN_W(8), .DIGITS(3)) u_b2d (.bin(bin), .bcd(bcd));

    // ------------------------------------------------------- hp_numbers ---
    reg  [7:0] hp, hp_max;
    reg  [2:0] idx;
    wire [7:0] ch;
    wire [3:0] len;
    hp_numbers #(.HP_W(8)) u_hpn (
        .hp(hp), .hp_max(hp_max), .idx(idx), .ch(ch), .len(len));

    // read the whole string out of the module, one character at a time
    task read_str;
        output [8*8-1:0] s;
        output integer n;
        integer k;
        begin
            s = {(8*8){1'b0}};
            n = len;
            for (k = 0; k < n; k = k + 1) begin
                idx = k[2:0];
                #1;
                s = (s << 8) | {56'b0, ch};
            end
        end
    endtask

    task expect_str;
        input [7:0] cur;
        input [7:0] mx;
        input [8*8-1:0] want;
        input integer want_n;
        reg [8*8-1:0] got;
        integer got_n;
        begin
            hp     = cur;
            hp_max = mx;
            #1;
            read_str(got, got_n);
            if (got_n !== want_n || got !== want) begin
                $display("FAIL: %0d/%0d -> \"%0s\" (len %0d), expected \"%0s\" (len %0d)",
                         cur, mx, got, got_n, want, want_n);
                errors = errors + 1;
            end else begin
                $display("  ok : %0d/%0d prints \"%0s\"", cur, mx, got);
            end
        end
    endtask

    integer i, d2, d1, d0;

    initial begin
        $display("== tb_hp_numbers ==");

        // ---- 1. double dabble, exhaustively over 0..255 ------------------
        for (i = 0; i < 256; i = i + 1) begin
            bin = i[7:0];
            #1;
            d2 = bcd[11:8];
            d1 = bcd[7:4];
            d0 = bcd[3:0];
            if (d2*100 + d1*10 + d0 !== i) begin
                $display("FAIL: binary_to_decimal(%0d) = %0d%0d%0d", i, d2, d1, d0);
                errors = errors + 1;
            end
            if (d2 > 9 || d1 > 9 || d0 > 9) begin
                $display("FAIL: binary_to_decimal(%0d) produced a non-BCD nibble", i);
                errors = errors + 1;
            end
        end
        if (errors == 0)
            $display("  ok : double dabble correct for all 256 input values");

        // ---- 2. the values named in the spec -----------------------------
        expect_str(  0,  40, "0/40",      4);
        expect_str(  1,  40, "1/40",      4);
        expect_str(  9,  40, "9/40",      4);
        expect_str( 10,  40, "10/40",     5);
        expect_str( 23,  40, "23/40",     5);
        expect_str( 40,  40, "40/40",     5);
        expect_str( 99, 100, "99/100",    6);
        expect_str(100, 100, "100/100",   7);
        expect_str(255, 255, "255/255",   7);

        // ---- 3. the real max-HP values from FSM_Verilog/stats_rom.v ------
        expect_str(200, 200, "200/200",   7);   // Gengar
        expect_str(174, 174, "174/174",   7);   // Lickitung
        expect_str(244, 244, "244/244",   7);   // Snorlax
        expect_str(153, 153, "153/153",   7);   // Pikachu
        expect_str(255, 255, "255/255",   7);   // Wobbuffet
        expect_str(150, 150, "150/150",   7);   // Caterpie
        expect_str(  7, 150, "7/150",     5);
        expect_str( 76, 153, "76/153",    6);

        // ---- 4. leading zeros really are suppressed ----------------------
        expect_str(  5, 200, "5/200",     5);
        expect_str( 50, 200, "50/200",    6);

        // ---- 5. defensive cases ------------------------------------------
        expect_str(255,  40, "40/40",     5);   // hp > max is clamped
        expect_str(  0,   0, "0/0",       3);   // no division anywhere
        expect_str( 99,   0, "0/0",       3);   // clamped to a zero max

        // ---- 6. reading past the end gives spaces ------------------------
        hp = 23; hp_max = 40; idx = 3'd7; #1;
        if (ch !== 8'h20) begin
            $display("FAIL: idx past the end should be a space, got 0x%02X", ch);
            errors = errors + 1;
        end else begin
            $display("  ok : reading past the end returns a space");
        end

        if (errors == 0) $display("tb_hp_numbers: PASS");
        else             $display("tb_hp_numbers: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
