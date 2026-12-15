// ETRI05_12T_openflow v1.3: functional models of the ETRI NSPL 0.5um 12T cells
// Source: NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.v; pin names aligned with LEF/Liberty/CDL/GDS:
//   TBUFX1: pin E -> EN
//   TBUFX2: pin E -> EN
//   LATCHX1: pin G -> CLK
// Filler cells added as empty modules. Power pins are implicit (not modelled).
`timescale 1ns/1ps
`celldefine

module INVX1 (
	input A, 
	output Y 
); 
	assign Y = ~A; 
endmodule

module INVX2 ( 
	input A, 
	output Y 
); 
	assign Y = ~A; 
endmodule

module INVX4 ( 
	input A, 
	output Y 
); 
	assign Y = ~A; 
endmodule

module INVX8 ( 
	input A, 
	output Y 
); 
	assign Y = ~A; 
endmodule

module BUFX2 ( 
	input A, 
	output Y 
); 
	assign Y = A; 
endmodule

module BUFX4 ( 
	input A, 
	output Y 
); 
	assign Y = A; 
endmodule

module CLKBUFX1 ( 
	input A, 
	output Y 
); 
	assign Y = A; 
endmodule

module CLKBUFX2 ( 
	input A, 
	output Y 
); 
	assign Y = A; 
endmodule

module CLKBUFX4 ( 
	input A, 
	output Y 
); 
	assign Y = A; 
endmodule

module AND2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = A & B;
endmodule

module AND2X2 ( 
	input A, B,
	output Y 
); 
	assign Y = A & B; 
endmodule

module NAND2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = ~(A & B); 
endmodule

module NAND3X1 ( 
	input A, B, C, 
	output Y 
); 
	assign Y = ~(A & B & C); 
endmodule

module OR2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = A | B; 
endmodule

module OR2X2 ( 
	input A, B, 
	output Y 
); 
	assign Y = A | B; 
endmodule

module NOR2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = ~(A | B); 
endmodule

module NOR3X1 ( 
	input A, B, C, 
	output Y 
); 
	assign Y = ~(A | B | C); 
endmodule

module XOR2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = A ^ B; 
endmodule

module XNOR2X1 ( 
	input A, B, 
	output Y 
); 
	assign Y = ~(A ^ B); 
endmodule

module AOI21X1 ( 
	input A, B, C, 
	output Y 
); 
	assign Y = ~((A & B) | C); 
endmodule

module AOI22X1 ( 
	input A, B, C, D, 
	output Y 
); 
	assign Y = ~((A & B) | (C & D)); 
endmodule

module OAI21X1 ( 
	input A, B, C, 
	output Y 
); 
	assign Y = ~((A | B) & C); 
endmodule

module OAI22X1 ( 
	input A, B, C, D, 
	output Y 
); 
	assign Y = ~((A | B) & (C | D)); 
endmodule

module MUX2X1 ( 
	input A, B, S, 
	output Y 
); 
	assign Y = S ? ~A : ~B; 
endmodule

module HAX1 ( 
	input A, B, 
	output S, CO 
); 
	assign S  = A ^ B;
	assign CO = A & B; 
endmodule

module FAX1 ( 
	input A, B, CI, 
	output S, CO
);
	assign S  = A ^ B ^ CI;
	assign CO = (A & B) | (B & CI) | (CI & A);
endmodule

module TBUFX1 ( 
	input A, EN, 
	output Y 
); 
	assign Y = EN ? ~A : 1'bz; 
endmodule

module TBUFX2 ( 
	input A, EN, 
	output Y
); 
	assign Y = EN ? ~A : 1'bz;
endmodule

module LATCHX1 ( 
	input D, CLK, 
	output reg Q 
); 
	always @(*) if (CLK) Q <= D; 
endmodule

module DFFPOSX1 ( 
	input D, CLK, 
	output reg Q 
);
	reg IQ;
	always @(negedge CLK) IQ <= D;
	always @(posedge CLK) Q <= IQ;
endmodule

module DFFNEGX1 ( 
	input D, CLK, 
	output reg Q
);
	reg IQ;
	always @(posedge CLK) IQ <= D;
	always @(negedge CLK) Q <= IQ;
endmodule

module DFFSRX1 ( 
	input D, CLK, R, S, 
	output reg Q
); 
	reg IQ;
	always @(negedge CLK or negedge R or negedge S) begin 
		if (!R) IQ = 1'b0; 
		else if (!S && R) IQ = 1'b1; 
		else if (!S && !R) IQ = 1'b0;
		else IQ <= D;
	end
	always @(posedge CLK or negedge R or negedge S) begin 
		Q <= IQ;
	end 
endmodule

module TIEHIX1 ( 
	output Y 
); 
	assign Y = 1'b1;
endmodule

module TIELOX1 (
    output Y
);
    assign Y = 1'b0;
endmodule

(* blackbox *)
module FILLX1 ();
endmodule

(* blackbox *)
module FILLX2 ();
endmodule

(* blackbox *)
module FILLX3 ();
endmodule

(* blackbox *)
module FILLX4 ();
endmodule
`endcelldefine
