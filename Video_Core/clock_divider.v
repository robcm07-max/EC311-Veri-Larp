`timescale 1ns / 1ps

module clock_divider(
    input clk,
    input rst,
    output pix_en
);

    reg [1:0] counter;

    always @(posedge clk) begin
        if (rst)
            counter <= 2'd0;
        else
            counter <= counter + 2'd1;
    end

    assign pix_en = !rst && (counter == 2'd3);

endmodule

