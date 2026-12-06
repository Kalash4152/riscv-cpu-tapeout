`default_nettype none
`timescale 1ns/1ps
(* keep_hierarchy="yes" *) module rev_byte(input wire [7:0] a,b,input wire sub,output wire [7:0] y,output wire carry);
    wire mid;
    csa_reversible lo(a[3:0],b[3:0]^{4{sub}},sub,y[3:0],mid);
    csa_reversible hi(a[7:4],b[7:4]^{4{sub}},mid,y[7:4],carry);
endmodule

(* keep_hierarchy="yes" *) module rev_compress(input wire [16:0] a,b,c,output wire [16:0] sum,carry);
    wire [16:0] cout;
    assign carry={cout[15:0],1'b0};
    genvar i;
    generate for(i=0;i<17;i=i+1) begin: bit_cell
        rev_full_adder fa(a[i],b[i],c[i],sum[i],cout[i], , );
    end endgenerate
endmodule

(* keep_hierarchy="yes" *) module rev_tree(input wire [16:0] p0,p1,p2,p3,p4,p5,p6,p7,output wire [16:0] s,c);
    wire [16:0] s0,c0,s1,c1,s2,c2,s3,c3,s4,c4,s5,c5;
    rev_compress l0(p0,p1,p2,s0,c0),l1(p3,p4,p5,s1,c1),l2(p6,p7,17'd0,s2,c2);
    rev_compress l3(s0,c0,s1,s3,c3),l4(c1,s2,c2,s4,c4);
    rev_compress l5(s3,c3,s4,s5,c5),l6(s5,c5,c4,s,c);
endmodule
`default_nettype wire
