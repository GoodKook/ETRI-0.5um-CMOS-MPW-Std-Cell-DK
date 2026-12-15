// 8 x 8 unsigned multiplier with registered inputs and output
// a, b are captured on a rising clock edge; p = a * b appears one clock later.
module mult8 (input clk, input rst_n, input [7:0] a, input [7:0] b, output reg [15:0] p);
  reg [7:0] ra, rb;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      ra <= 8'd0; rb <= 8'd0; p <= 16'd0;
    end else begin
      ra <= a; rb <= b;
      p  <= ra * rb;
    end
endmodule
