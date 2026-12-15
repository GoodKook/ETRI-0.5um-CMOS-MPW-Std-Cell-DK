// ETRI05_12T_openflow v1.3: Timing-enabled Verilog models for SDF Back-annotation
// Derived from NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.v
`timescale 1ns/1ps
`celldefine

module INVX1 (input A, output Y);
    assign Y = ~A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module INVX2 (input A, output Y);
    assign Y = ~A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module INVX4 (input A, output Y);
    assign Y = ~A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module INVX8 (input A, output Y);
    assign Y = ~A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module BUFX2 (input A, output Y);
    assign Y = A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module BUFX4 (input A, output Y);
    assign Y = A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module CLKBUFX1 (input A, output Y);
    assign Y = A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module CLKBUFX2 (input A, output Y);
    assign Y = A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module CLKBUFX4 (input A, output Y);
    assign Y = A;
    specify
        (A => Y) = (0.1, 0.1);
    endspecify
endmodule

module AND2X1 (input A, B, output Y);
    assign Y = A & B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module AND2X2 (input A, B, output Y);
    assign Y = A & B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module NAND2X1 (input A, B, output Y);
    assign Y = ~(A & B);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module NAND3X1 (input A, B, C, output Y);
    assign Y = ~(A & B & C);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
    endspecify
endmodule

module OR2X1 (input A, B, output Y);
    assign Y = A | B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module OR2X2 (input A, B, output Y);
    assign Y = A | B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module NOR2X1 (input A, B, output Y);
    assign Y = ~(A | B);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module NOR3X1 (input A, B, C, output Y);
    assign Y = ~(A | B | C);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
    endspecify
endmodule

module XOR2X1 (input A, B, output Y);
    assign Y = A ^ B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module XNOR2X1 (input A, B, output Y);
    assign Y = ~(A ^ B);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
    endspecify
endmodule

module AOI21X1 (input A, B, C, output Y);
    assign Y = ~((A & B) | C);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
    endspecify
endmodule

module AOI22X1 (input A, B, C, D, output Y);
    assign Y = ~((A & B) | (C & D));
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
        (D => Y) = (0.1, 0.1);
    endspecify
endmodule

module OAI21X1 (input A, B, C, output Y);
    assign Y = ~((A | B) & C);
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
    endspecify
endmodule

module OAI22X1 (input A, B, C, D, output Y);
    assign Y = ~((A | B) & (C | D));
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (C => Y) = (0.1, 0.1);
        (D => Y) = (0.1, 0.1);
    endspecify
endmodule

module MUX2X1 (input A, B, S, output Y);
    assign Y = S ? ~A : ~B;
    specify
        (A => Y) = (0.1, 0.1);
        (B => Y) = (0.1, 0.1);
        (S => Y) = (0.1, 0.1);
    endspecify
endmodule

module HAX1 (input A, B, output S, CO);
    assign S  = A ^ B;
    assign CO = A & B;
    specify
        (A => S)  = (0.1, 0.1);
        (B => S)  = (0.1, 0.1);
        (A => CO) = (0.1, 0.1);
        (B => CO) = (0.1, 0.1);
    endspecify
endmodule

module FAX1 (input A, B, CI, output S, CO);
    assign S  = A ^ B ^ CI;
    assign CO = (A & B) | (B & CI) | (CI & A);
    specify
        (A  => S)  = (0.1, 0.1);
        (B  => S)  = (0.1, 0.1);
        (CI => S)  = (0.1, 0.1);
        (A  => CO) = (0.1, 0.1);
        (B  => CO) = (0.1, 0.1);
        (CI => CO) = (0.1, 0.1);
    endspecify
endmodule

module TBUFX1 (input A, EN, output Y);
    assign Y = EN ? ~A : 1'bz;
    specify
        (A  => Y) = (0.1, 0.1);
        (EN => Y) = (0.1, 0.1);
    endspecify
endmodule

module TBUFX2 (input A, EN, output Y);
    assign Y = EN ? ~A : 1'bz;
    specify
        (A  => Y) = (0.1, 0.1);
        (EN => Y) = (0.1, 0.1);
    endspecify
endmodule

module LATCHX1 (input D, CLK, output reg Q);
    reg notifier;
    always @(*) begin
        if (CLK) Q <= D;
    end
    always @(notifier) begin
        Q <= 1'bx;
    end
    specify
        (D   => Q) = (0.1, 0.1);
        (CLK => Q) = (0.1, 0.1);
        $setuphold(negedge CLK, posedge D, 0.1, 0.1, notifier);
        $setuphold(negedge CLK, negedge D, 0.1, 0.1, notifier);
    endspecify
endmodule

module DFFPOSX1 (input D, CLK, output reg Q);
    reg notifier;
    always @(posedge CLK) begin
        Q <= D;
    end
    always @(notifier) begin
        Q <= 1'bx;
    end
    specify
        (posedge CLK => (Q +: D)) = (0.1, 0.1);
        $setuphold(posedge CLK, posedge D, 0.1, 0.1, notifier);
        $setuphold(posedge CLK, negedge D, 0.1, 0.1, notifier);
    endspecify
endmodule

module DFFNEGX1 (input D, CLK, output reg Q);
    reg notifier;
    always @(negedge CLK) begin
        Q <= D;
    end
    always @(notifier) begin
        Q <= 1'bx;
    end
    specify
        (negedge CLK => (Q +: D)) = (0.1, 0.1);
        $setuphold(negedge CLK, posedge D, 0.1, 0.1, notifier);
        $setuphold(negedge CLK, negedge D, 0.1, 0.1, notifier);
    endspecify
endmodule

module DFFSRX1 (input D, CLK, R, S, output reg Q);
    reg notifier;
    wire R_and_S = R & S;
    always @(posedge CLK or negedge R or negedge S) begin
        if (!R)
            Q <= 1'b0;
        else if (!S)
            Q <= 1'b1;
        else
            Q <= D;
    end
    always @(notifier) begin
        Q <= 1'bx;
    end
    specify
        if (R && S) (posedge CLK => (Q +: D)) = (0.1, 0.1);
        (negedge R => (Q +: 1'b0)) = (0.1, 0.1);
        (negedge S => (Q +: 1'b1)) = (0.1, 0.1);
        $setuphold(posedge CLK &&& R_and_S, posedge D, 0.1, 0.1, notifier);
        $setuphold(posedge CLK &&& R_and_S, negedge D, 0.1, 0.1, notifier);
        $recrem(posedge R, posedge CLK, 0.1, 0.1, notifier);
        $recrem(posedge S, posedge CLK, 0.1, 0.1, notifier);
        $width(posedge CLK, 0.1, 0, notifier);
        $width(negedge CLK, 0.1, 0, notifier);
        $width(negedge R, 0.1, 0, notifier);
        $width(negedge S, 0.1, 0, notifier);
    endspecify
endmodule

module TIEHIX1 (output Y);
    assign Y = 1'b1;
endmodule

module TIELOX1 (output Y);
    assign Y = 1'b0;
endmodule

(* blackbox *) module FILLX1 (); endmodule
(* blackbox *) module FILLX2 (); endmodule
(* blackbox *) module FILLX3 (); endmodule
(* blackbox *) module FILLX4 (); endmodule

`endcelldefine
