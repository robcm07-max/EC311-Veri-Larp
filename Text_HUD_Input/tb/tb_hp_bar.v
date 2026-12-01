`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: tb_hp_bar
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// Self-checking testbench for hp_bar.
//
// Checks: the internal divider really produces floor(hp*W_INNER/hp_max), the
// colour thresholds land exactly on 50 % and 20 %, zero HP and full HP are
// right, hp > hp_max is clamped, hp_max == 0 never divides, the frame is
// exactly one pixel thick, and nothing is drawn outside the widget rectangle.
//////////////////////////////////////////////////////////////////////////////////

module tb_hp_bar;

    localparam X0 = 48, Y0 = 25, W = 120, H = 6;
    localparam W_INNER = W - 2;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #5 clk = ~clk;

    reg  [7:0] hp, hp_max;
    reg  [8:0] x, y;
    wire       frame_pix, fill_pix, empty_pix;
    wire [1:0] color_sel;

    hp_bar #(.X0(X0), .Y0(Y0), .W(W), .H(H), .HP_W(8)) dut (
        .clk(clk), .rst(rst), .hp(hp), .hp_max(hp_max), .x(x), .y(y),
        .frame_pix(frame_pix), .fill_pix(fill_pix),
        .empty_pix(empty_pix), .color_sel(color_sel));

    integer errors = 0;

    task settle;                 // let the divider finish
        integer k;
        begin
            for (k = 0; k < 40; k = k + 1) @(posedge clk);
            #1;
        end
    endtask

    // count the filled pixels across one row of the track
    task measure_fill;
        output integer n;
        integer px;
        begin
            n = 0;
            y = Y0 + 1;
            for (px = X0 + 1; px < X0 + 1 + W_INNER; px = px + 1) begin
                x = px[8:0];
                #1;
                if (fill_pix) n = n + 1;
            end
        end
    endtask

    task check_fill;
        input [7:0] cur;
        input [7:0] mx;
        input integer want;
        integer got;
        begin
            hp = cur; hp_max = mx;
            settle;
            measure_fill(got);
            if (got !== want) begin
                $display("FAIL: hp %0d/%0d -> fill %0d px, expected %0d",
                         cur, mx, got, want);
                errors = errors + 1;
            end else begin
                $display("  ok : hp %3d/%3d -> %3d of %0d px", cur, mx, got,
                         W_INNER);
            end
        end
    endtask

    task check_colour;
        input [7:0] cur;
        input [7:0] mx;
        input [1:0] want;
        input [8*8-1:0] label;
        begin
            hp = cur; hp_max = mx;
            settle;
            if (color_sel !== want) begin
                $display("FAIL: hp %0d/%0d colour %0d, expected %0d (%0s)",
                         cur, mx, color_sel, want, label);
                errors = errors + 1;
            end else begin
                $display("  ok : hp %3d/%3d -> %0s", cur, mx, label);
            end
        end
    endtask

    integer px, py, n, expect_n;
    integer frame_count;

    initial begin
        $display("== tb_hp_bar ==");
        hp = 0; hp_max = 0; x = 0; y = 0;
        repeat (4) @(posedge clk);
        rst = 1'b0;

        // ---- 1. fill length, against floor(hp*118/hp_max) ----------------
        check_fill(  0, 200, 0);
        check_fill(200, 200, W_INNER);
        check_fill(100, 200, W_INNER / 2);
        check_fill( 50, 200, (50  * W_INNER) / 200);
        check_fill( 23,  40, (23  * W_INNER) / 40);
        check_fill(  1, 255, (1   * W_INNER) / 255);
        check_fill(254, 255, (254 * W_INNER) / 255);
        check_fill(  7, 150, (7   * W_INNER) / 150);
        check_fill(153, 153, W_INNER);
        check_fill( 76, 153, (76  * W_INNER) / 153);

        // ---- 2. defensive cases ------------------------------------------
        check_fill(255,  40, W_INNER);     // hp > max clamps to a full bar
        check_fill( 99,   0, 0);           // hp_max == 0: never divide
        check_fill(  0,   0, 0);

        // ---- 3. colour thresholds ----------------------------------------
        // green is strictly above 50 %, so exactly half is yellow
        check_colour(200, 200, 2'd0, "green");
        check_colour(101, 200, 2'd0, "green");
        check_colour(100, 200, 2'd1, "yellow");   // exactly 50 %
        check_colour( 41, 200, 2'd1, "yellow");
        check_colour( 40, 200, 2'd2, "red");      // exactly 20 %
        check_colour(  1, 200, 2'd2, "red");
        check_colour(  0, 200, 2'd3, "empty");
        check_colour( 21,  40, 2'd0, "green");    // 52.5 %
        check_colour( 20,  40, 2'd1, "yellow");   // exactly 50 %
        check_colour(  8,  40, 2'd2, "red");      // exactly 20 %
        check_colour(  9,  40, 2'd1, "yellow");   // 22.5 %

        // ---- 4. fill + empty always tile the track exactly ---------------
        hp = 23; hp_max = 40;
        settle;
        n = 0;
        y = Y0 + 2;
        for (px = X0 + 1; px < X0 + 1 + W_INNER; px = px + 1) begin
            x = px[8:0]; #1;
            if (fill_pix === empty_pix) begin       // must be exactly one
                $display("FAIL: x=%0d fill=%b empty=%b", px, fill_pix, empty_pix);
                errors = errors + 1;
            end
            if (frame_pix) begin
                $display("FAIL: frame_pix inside the track at x=%0d", px);
                errors = errors + 1;
            end
            n = n + 1;
        end
        $display("  ok : fill and empty tile all %0d track pixels, no overlap", n);

        // ---- 5. the frame is exactly one pixel thick ---------------------
        frame_count = 0;
        for (py = Y0 - 2; py < Y0 + H + 2; py = py + 1) begin
            for (px = X0 - 2; px < X0 + W + 2; px = px + 1) begin
                x = px[8:0]; y = py[8:0]; #1;
                if (frame_pix) frame_count = frame_count + 1;
                // nothing at all outside the widget rectangle
                if ((px < X0 || px >= X0 + W || py < Y0 || py >= Y0 + H) &&
                    (frame_pix || fill_pix || empty_pix)) begin
                    $display("FAIL: drew outside the bar at (%0d,%0d)", px, py);
                    errors = errors + 1;
                end
            end
        end
        expect_n = W*H - (W-2)*(H-2);
        if (frame_count !== expect_n) begin
            $display("FAIL: frame is %0d px, expected a 1 px ring of %0d",
                     frame_count, expect_n);
            errors = errors + 1;
        end else begin
            $display("  ok : 1 px frame (%0d px), nothing drawn outside the bar",
                     frame_count);
        end

        // ---- 6. reset clears the fill ------------------------------------
        hp = 200; hp_max = 200;
        settle;
        rst = 1'b1;
        repeat (3) @(posedge clk);
        #1;
        measure_fill(n);
        if (n !== 0) begin
            $display("FAIL: reset should empty the bar, got %0d px", n);
            errors = errors + 1;
        end else begin
            $display("  ok : reset empties the bar");
        end

        if (errors == 0) $display("tb_hp_bar: PASS");
        else             $display("tb_hp_bar: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
