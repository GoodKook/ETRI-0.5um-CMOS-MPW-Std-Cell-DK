// Self-checking stimulus for Yosys "sim": a 16-bit LFSR drives a and b; a reference product,
// delayed like the design, is compared with p every cycle. err counts mismatches.
module tb_mult8 (input clk, input rst_n, output [7:0] a, output [7:0] b, output [15:0] p,
                 output [15:0] expect, output ok, output [7:0] err);
  reg [15:0] lfsr;
  reg [15:0] e1, e2;
  reg [1:0] valid;
  reg [7:0] nerr;
  wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
  assign a = lfsr[7:0];
  assign b = lfsr[15:8];
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      lfsr <= 16'hACE1; e1 <= 16'd0; e2 <= 16'd0; valid <= 2'd0; nerr <= 8'd0;
    end else begin
      lfsr <= {lfsr[14:0], fb};
      e1 <= a * b;
      e2 <= e1;
      valid <= {valid[0], 1'b1};
      if (valid[1] && p != e2) nerr <= nerr + 8'd1;
    end
  assign expect = e2;
  assign ok = valid[1] && (nerr == 8'd0);
  assign err = nerr;
  mult8 dut (.clk(clk), .rst_n(rst_n), .a(a), .b(b), .p(p));
endmodule
