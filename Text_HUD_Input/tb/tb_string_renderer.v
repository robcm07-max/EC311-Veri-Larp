`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_string_renderer
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// The "HELLO WORLD" demonstration asked for in Phase 1, done in simulation so
// it can be checked without a monitor.
//
// Three string_renderer instances draw three fixed strings at three different
// character positions, plus one instance drawing a single character.  The
// testbench rasterises the whole logical screen, ORs the four layers the way a
// compositor would, prints the result as ASCII art, and self-checks the
// alignment: each string must start exactly at its own COL0/ROW0 cell and
// occupy exactly LEN cells.
//////////////////////////////////////////////////////////////////////////////////

module tb_string_renderer;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg [8:0] x = 0, y = 0;

    wire p_hello, h_hello;
    wire p_num,   h_num;
    wire p_low,   h_low;
    wire p_char,  h_char;

    string_renderer #(.LEN(11), .TEXT("HELLO WORLD"), .COL0(2),  .ROW0(1))
        u_hello (.clk(clk), .x(x), .y(y), .pix(p_hello), .hit(h_hello));

    string_renderer #(.LEN(15), .TEXT("HP 23/40 -- 57%"), .COL0(2), .ROW0(3))
        u_num   (.clk(clk), .x(x), .y(y), .pix(p_num),   .hit(h_num));

    string_renderer #(.LEN(26), .TEXT("abcdefghijklmnopqrstuvwxyz"),
                      .COL0(2), .ROW0(5))
        u_low   (.clk(clk), .x(x), .y(y), .pix(p_low),   .hit(h_low));

    // a single character on its own, at the far right
    string_renderer #(.LEN(1), .TEXT("Z"), .COL0(35), .ROW0(7))
        u_char  (.clk(clk), .x(x), .y(y), .pix(p_char),  .hit(h_char));

    wire pix = p_hello | p_num | p_low | p_char;
    wire hit = h_hello | h_num | h_low | h_char;

    integer errors = 0;
    integer px, py, lit;
    integer first_col, last_col;
    reg     any_in_row;

    // walk one character row and find the first and last cell that any
    // string claims
    task row_extent;
        input integer crow;
        output integer c_first;
        output integer c_last;
        integer c, r, sx, sy;
        reg claimed;
        begin
            c_first = -1;
            c_last  = -1;
            for (c = 0; c < 40; c = c + 1) begin
                claimed = 1'b0;
                // probe the middle of the cell
                x = c * 8 + 4;
                y = crow * 8 + 4;
                @(posedge clk); @(posedge clk); @(posedge clk); #1;
                if (hit) claimed = 1'b1;
                if (claimed) begin
                    if (c_first == -1) c_first = c;
                    c_last = c;
                end
            end
        end
    endtask

    task check_extent;
        input integer crow;
        input integer want_first;
        input integer want_len;
        input [8*16-1:0] label;
        integer f, l;
        begin
            row_extent(crow, f, l);
            if (f !== want_first || (l - f + 1) !== want_len) begin
                $display("FAIL: %0s on row %0d occupies cols %0d..%0d, expected %0d..%0d",
                         label, crow, f, l, want_first,
                         want_first + want_len - 1);
                errors = errors + 1;
            end else begin
                $display("  ok : %0s occupies cols %0d..%0d on row %0d",
                         label, f, l, crow);
            end
        end
    endtask

    initial begin
        $display("== tb_string_renderer ==");

        // ---- alignment: every string starts and ends where it was told ---
        check_extent(1, 2,  11, "HELLO WORLD");
        check_extent(3, 2,  15, "HP 23/40 -- 57%");
        check_extent(5, 2,  26, "lowercase a-z");

        // the lone 'Z' sits by itself on character row 7
        x = 35*8 + 4; y = 7*8 + 4;
        @(posedge clk); @(posedge clk); @(posedge clk); #1;
        if (!h_char) begin
            $display("FAIL: the single character at col 35 was not drawn");
            errors = errors + 1;
        end else begin
            $display("  ok : a single character renders on its own at col 35");
        end

        // nothing outside a string's row
        x = 2*8 + 4; y = 2*8 + 4;
        @(posedge clk); @(posedge clk); @(posedge clk); #1;
        if (hit) begin
            $display("FAIL: something was drawn on an empty character row");
            errors = errors + 1;
        end else begin
            $display("  ok : empty character rows stay empty");
        end

        // ---- rasterise and print -----------------------------------------
        lit = 0;
        $display("");
        $display("  --- string_renderer output, logical rows 0..7 ---");
        for (py = 0; py < 56; py = py + 1) begin
            $write("  |");
            for (px = 0; px < 256; px = px + 1) begin
                x = px[8:0];
                y = py[8:0];
                @(posedge clk);
                #1;
                // the pipeline is 2 deep, so what comes out now belongs to
                // the coordinate presented 2 clocks ago; print it shifted
                if (px >= 2) begin
                    $write("%0s", pix ? "#" : ".");
                    if (pix) lit = lit + 1;
                end
            end
            $write("|\n");
        end
        $display("");

        if (lit == 0) begin
            $display("FAIL: nothing was drawn");
            errors = errors + 1;
        end else begin
            $display("  ok : %0d pixels drawn across the three strings", lit);
        end

        if (errors == 0) $display("tb_string_renderer: PASS");
        else             $display("tb_string_renderer: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
