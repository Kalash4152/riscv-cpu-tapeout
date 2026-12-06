`default_nettype none
`timescale 1ns/1ps
module feynman(
    input wire A,B,
    output wire P,Q
);
assign P = A;
assign Q = A ^ B;
endmodule
(* keep_hierarchy="yes" *) module peres(
    input wire A,B,C,
    output wire P,Q,R
);
assign P = A;
assign Q = A ^ B;
assign R = (A & B) ^ C;
endmodule
(* keep_hierarchy="yes" *) module rev_full_adder(
    input wire A,B,Cin,
    output wire Sum,Cout,
    output wire g1,g2 // garbage outputs
);

wire p1,q1,r1;
wire p2,q2,r2;

peres pg1(A,B,1'b0,p1,q1,r1);
peres pg2(q1,Cin,r1,p2,q2,r2);

assign Sum  = q2;
assign Cout = r2;

// garbage outputs (important in reversible logic)
assign g1 = p1;
assign g2 = p2;

endmodule
module csa_reversible(
    input wire [3:0] A,B,
    input wire Cin,
    output wire [3:0] Sum,
    output wire Cout
);

wire [3:0] s0,s1;
wire c0_1,c0_2,c0_3,c0_4;
wire c1_1,c1_2,c1_3,c1_4;
wire g[15:0];

// Cin = 0 path
rev_full_adder r0(A[0],B[0],1'b0,s0[0],c0_1,g[0],g[1]);
rev_full_adder r1(A[1],B[1],c0_1,s0[1],c0_2,g[2],g[3]);
rev_full_adder r2(A[2],B[2],c0_2,s0[2],c0_3,g[4],g[5]);
rev_full_adder r3(A[3],B[3],c0_3,s0[3],c0_4,g[6],g[7]);

// Cin = 1 path
rev_full_adder r4(A[0],B[0],1'b1,s1[0],c1_1,g[8],g[9]);
rev_full_adder r5(A[1],B[1],c1_1,s1[1],c1_2,g[10],g[11]);
rev_full_adder r6(A[2],B[2],c1_2,s1[2],c1_3,g[12],g[13]);
rev_full_adder r7(A[3],B[3],c1_3,s1[3],c1_4,g[14],g[15]);

assign Sum  = Cin ? s1 : s0;
assign Cout = Cin ? c1_4 : c0_4;

endmodule
`default_nettype wire
