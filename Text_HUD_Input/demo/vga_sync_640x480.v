`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: vga_sync_640x480
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// DEMO SUPPORT ONLY.  Person 2 owns the real VGA controller; this minimal
// timing generator exists so that the HUD can be shown on a monitor on its own,
// before the rest of the graphics pipeline is finished.  Do not instantiate it
// in the production design -- use Person 2's controller and feed hud_top from
// that instead.
//
// 640 x 480 @ 60 Hz, industry standard timing:
//      horizontal : 640 visible + 16 front porch + 96 sync + 48 back porch = 800
//      vertical   : 480 visible + 10 front porch +  2 sync + 33 back porch = 525
//      sync polarity: both negative
//
// The pixel clock is generated as a 1-in-4 ENABLE off the 100 MHz system
// clock, giving 25.00 MHz instead of the nominal 25.175 MHz (0.7 % slow, which
// every monitor tolerates).  Using an enable rather than a divided-down clock
// keeps the whole design in ONE clock domain, which is exactly what the project
// rules ask for -- no generated clocks, no clock-domain crossings.  For a
// pixel-perfect 25.175 MHz, replace this with an MMCM/PLL.
//
// Logical game pixels: the HUD works in a 320 x 240 space, so each logical
// pixel is a 2 x 2 block on the monitor.  That is just px >> 1 and py >> 1.
//
// frame_start is a single pixel-enable-wide pulse at the first pixel of
// vertical blanking.  That is when hud_composer repaints, safely off-screen.
//
// ALIGNMENT -- why nothing needs delaying here:
// hud_top answers 2 SYSTEM clocks after the x / y it was given, and one pixel
// lasts 4 system clocks.  So by the time the next pixel enable arrives, the
// HUD has long since settled on the colour for the pixel currently being
// displayed.  Sample hud_rgb into the VGA output registers on pix_en together
// with hsync / vsync / video_on and everything lines up with no extra delay
// logic at all.  (hud_top still publishes hud_x / hud_y, which is what a
// compositor clocking the HUD at one pixel per clock would need -- and what
// tb_hud_demo_top uses to prove the alignment.)
//////////////////////////////////////////////////////////////////////////////////

module vga_sync_640x480(
    input        clk,            // 100 MHz system clock
    input        rst,            // synchronous, active high

    output       pix_en,         // one clock in four: the pixel tick
    output [9:0] px,             // 0..799 horizontal counter
    output [9:0] py,             // 0..524 vertical counter
    output [8:0] lx,             // logical x = px >> 1
    output [8:0] ly,             // logical y = py >> 1
    output       frame_start,    // pulse at the first pixel of vblank

    output       hsync,
    output       vsync,
    output       video_on
    );

    localparam H_VIS = 640, H_FP = 16, H_SY = 96, H_BP = 48;
    localparam V_VIS = 480, V_FP = 10, V_SY =  2, V_BP = 33;
    localparam H_TOT = H_VIS + H_FP + H_SY + H_BP;   // 800
    localparam V_TOT = V_VIS + V_FP + V_SY + V_BP;   // 525

    // ---- 1-in-4 pixel enable (25 MHz from 100 MHz) -----------------------
    reg [1:0] divider;
    always @(posedge clk)
        if (rst) divider <= 2'd0;
        else     divider <= divider + 2'd1;
    assign pix_en = (divider == 2'd3);

    // ---- the two counters ------------------------------------------------
    reg [9:0] hcnt, vcnt;
    always @(posedge clk) begin
        if (rst) begin
            hcnt <= 10'd0;
            vcnt <= 10'd0;
        end else if (pix_en) begin
            if (hcnt == H_TOT - 1) begin
                hcnt <= 10'd0;
                vcnt <= (vcnt == V_TOT - 1) ? 10'd0 : vcnt + 10'd1;
            end else begin
                hcnt <= hcnt + 10'd1;
            end
        end
    end

    assign px = hcnt;
    assign py = vcnt;
    assign lx = hcnt[9:1];
    assign ly = vcnt[9:1];

    assign video_on = (hcnt < H_VIS) && (vcnt < V_VIS);
    assign hsync    = ~((hcnt >= H_VIS + H_FP) && (hcnt < H_VIS + H_FP + H_SY));
    assign vsync    = ~((vcnt >= V_VIS + V_FP) && (vcnt < V_VIS + V_FP + V_SY));

    // first pixel of vertical blanking
    assign frame_start = pix_en && (vcnt == V_VIS) && (hcnt == 10'd0);

endmodule
