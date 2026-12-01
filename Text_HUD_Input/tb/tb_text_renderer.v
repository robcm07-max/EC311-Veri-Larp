`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_text_renderer
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Checks the font ROM, the text buffer and the two-stage pixel pipeline.
//
// What it proves:
//   1. font_rom returns the expected bitmap rows for a few known glyphs
//      (this is the orientation / row-order / bit-order check).
//   2. text_renderer's x_dly / y_dly really are the coordinates that the
//      pixel on its output belongs to, i.e. the pipeline is aligned.
//   3. A string written into text_buffer comes back out of the pixel path as
//      the right picture -- the testbench rasterises it and compares against
//      the font ROM, then also prints it as ASCII art so a human can look.
//   4. Pixels outside the 320x240 grid are blanked.
//////////////////////////////////////////////////////////////////////////////////

module tb_text_renderer;

    localparam COLS = 40, ROWS = 30, AW = 11;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    integer errors = 0;

    // ---------------------------------------------------------------- font --
    reg  [6:0] f_code;
    reg  [2:0] f_row;
    wire [7:0] f_bits;
    font_rom u_font_check (.clk(clk), .char_code(f_code), .row(f_row),
                           .row_bits(f_bits));

    task font_expect;
        input [6:0] code;
        input [2:0] r;
        input [7:0] want;
        begin
            f_code = code;
            f_row  = r;
            @(posedge clk);
            #1;
            if (f_bits !== want) begin
                $display("FAIL: font 0x%02X row %0d = 8'b%b, expected 8'b%b",
                         code, r, f_bits, want);
                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------------- text pipeline --
    reg         we    = 1'b0;
    reg  [AW-1:0] waddr = 0;
    reg  [7:0]  wdata = 8'h20;

    reg  [8:0]  x = 0, y = 0;

    wire [AW-1:0] raddr;
    wire [7:0]  rdata;
    wire        text_pix, in_range;
    wire [8:0]  x_dly, y_dly;

    text_buffer #(.COLS(COLS), .ROWS(ROWS), .AW(AW)) u_buf (
        .clk(clk), .we(we), .waddr(waddr), .wdata(wdata),
        .raddr(raddr), .rdata(rdata));

    text_renderer #(.COLS(COLS), .ROWS(ROWS), .AW(AW)) u_txt (
        .clk(clk), .x(x), .y(y),
        .char_addr(raddr), .char_code(rdata),
        .text_pix(text_pix), .x_dly(x_dly), .y_dly(y_dly),
        .in_range(in_range));

    task put_char;
        input integer c;
        input integer r;
        input [7:0]   ch;
        begin
            // drive on the falling edge so there is no race with the RAM's
            // own posedge-clocked write
            @(negedge clk);
            waddr = r * COLS + c;
            wdata = ch;
            we    = 1'b1;
            @(negedge clk);
            we    = 1'b0;
        end
    endtask

    task put_string;
        input integer c0;
        input integer r;
        input [8*16-1:0] s;
        input integer n;
        integer k;
        begin
            // a string literal is right-justified in the 16-byte argument,
            // so character k of an n-character string sits at byte n-1-k
            for (k = 0; k < n; k = k + 1)
                put_char(c0 + k, r, s[(n-1-k)*8 +: 8]);
        end
    endtask

    // ---- golden model: what should pixel (px,py) be? ----------------------
    // Reads the font ROM behind the scenes through the hierarchical name, so
    // the check is independent of the pipeline under test.
    function expected_pix;
        input integer px;
        input integer py;
        reg [7:0] ch;
        reg [7:0] bits;
        begin
            if (px >= 320 || py >= 240) begin
                expected_pix = 1'b0;
            end else begin
                ch   = u_buf.mem[(py/8)*COLS + (px/8)];
                bits = u_font_check.rom[{ch[6:0], py[2:0]}];
                expected_pix = bits[7 - (px % 8)];
            end
        end
    endfunction

    integer px, py, scanned, lit;
    reg [8:0] line [0:359];        // one scan line of expected pixels

    initial begin
        $display("== tb_text_renderer ==");

        // ---- 1. font orientation / bit order -----------------------------
        // 'I' (0x49) row 0 is the top bar: .#####..  = 8'b01111100
        font_expect(7'h49, 3'd0, 8'b01111100);
        // 'I' row 3 is the middle stem:    ...#....  = 8'b00010000
        font_expect(7'h49, 3'd3, 8'b00010000);
        // 'L' (0x4C) row 0 is the top of the stem only
        font_expect(7'h4C, 3'd0, 8'b01000000);
        // 'L' row 6 is the foot
        font_expect(7'h4C, 3'd6, 8'b01111100);
        // space is blank on every row
        font_expect(7'h20, 3'd0, 8'h00);
        font_expect(7'h20, 3'd7, 8'h00);
        // '/' leans the right way: top row has the rightmost pixel set
        font_expect(7'h2F, 3'd0, 8'b00000100);
        font_expect(7'h2F, 3'd6, 8'b01000000);
        // the cursor arrow (0x10) is widest in the middle
        font_expect(7'h10, 3'd3, 8'b01111000);
        $display("  ok : font ROM orientation, row order and bit order");

        // ---- 2. write a string into the buffer ---------------------------
        put_string(2, 1, "HELLO WORLD", 11);
        put_string(1, 3, "HP 23/40", 8);
        put_char(0, 5, 8'h10);              // cursor arrow at the left edge

        // ---- 3. raster-scan and compare ----------------------------------
        // Feed a continuous coordinate stream and check text_pix against the
        // golden model using the pipeline's own x_dly / y_dly.
        scanned = 0;
        lit     = 0;
        for (py = 0; py < 48; py = py + 1) begin
            for (px = 0; px < 324; px = px + 1) begin
                x = px[8:0];
                y = py[8:0];
                @(posedge clk);
                #1;
                if (x_dly < 320 && y_dly < 240) begin
                    scanned = scanned + 1;
                    if (text_pix) lit = lit + 1;
                    if (text_pix !== expected_pix(x_dly, y_dly)) begin
                        if (errors < 10)
                            $display("FAIL: pixel (%0d,%0d) = %b, expected %b",
                                     x_dly, y_dly, text_pix,
                                     expected_pix(x_dly, y_dly));
                        errors = errors + 1;
                    end
                end
            end
        end
        $display("  ok : %0d pixels rasterised, %0d lit, pipeline aligned",
                 scanned, lit);
        if (lit == 0) begin
            $display("FAIL: nothing was drawn at all");
            errors = errors + 1;
        end

        // ---- 4. off-screen pixels are blanked ----------------------------
        x = 9'd330; y = 9'd10;
        @(posedge clk); @(posedge clk); @(posedge clk); #1;
        if (text_pix !== 1'b0 || in_range !== 1'b0) begin
            $display("FAIL: x=330 should be blanked (pix=%b in_range=%b)",
                     text_pix, in_range);
            errors = errors + 1;
        end
        x = 9'd10; y = 9'd250;
        @(posedge clk); @(posedge clk); @(posedge clk); #1;
        if (text_pix !== 1'b0 || in_range !== 1'b0) begin
            $display("FAIL: y=250 should be blanked (pix=%b in_range=%b)",
                     text_pix, in_range);
            errors = errors + 1;
        end
        $display("  ok : pixels outside 320x240 are blanked");

        // ---- 5. print it so a human can read it --------------------------
        $display("");
        $display("  --- what the text layer looks like (rows 0..5) ---");
        for (py = 0; py < 48; py = py + 1) begin
            $write("  |");
            for (px = 0; px < 120; px = px + 1)
                $write("%s", expected_pix(px, py) ? "#" : ".");
            $write("|\n");
        end
        $display("");

        if (errors == 0) $display("tb_text_renderer: PASS");
        else             $display("tb_text_renderer: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
