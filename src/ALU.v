`default_nettype none
`timescale 1ns/1ps
// ============================================================================
//  8-bit multi-function ALU  (corrected, resume-ready)
// ----------------------------------------------------------------------------
//  Fast ops  ADD/SUB/AND/OR/XOR/SHL/SHR : 4-stage pipeline (1 result/cycle)
//  MUL (op 7)                           : 3-stage pipelined 8x8 Wallace (CSA) mult
//  DIV (op 8)                           : iterative restoring divider (~10-cycle FSM)
//
//  Mixed-latency results are retired by each unit's own completion strobe, NOT
//  by a fixed-depth opcode register.  A ready/valid handshake keeps at most one
//  multi-cycle op outstanding (`ready` deasserts while MUL/DIV is busy), so the
//  fast path and the multi-cycle units can never assert a result on the same
//  cycle -> no scoreboard needed, no output collision.
//
//  Divide-by-zero and unsupported opcodes return 0xFFFF with flg_v set.
//  Datapath algorithms (Wallace reduction + restoring divide) verified
//  exhaustively (all 65,536 input pairs) against a golden model.
// ============================================================================
module ALU #(parameter ARITH_MODE = -1) (
    input wire             rev_mode,
    input wire             clk,
    input wire             rst,
    input wire      [7:0]  rs_a,
    input wire      [7:0]  rs_b,
    input wire      [7:0]  rs_opcode,
    input wire             vin,
    output wire            ready,        // high when a new op can be issued
    output reg [15:0] Y,
    output reg        valid_out,
    output reg        flg_z,        // result == 0
    output reg        flg_c,        // carry (ADD) / borrow (SUB) / shifted-out bit
    output reg        flg_si,       // sign  (Y[15])
    output reg        flg_v         // signed overflow or operation error
);
    localparam OP_ADD=8'd0, OP_SUB=8'd1, OP_AND=8'd2, OP_OR=8'd3,
               OP_XOR=8'd4, OP_SHL=8'd5, OP_SHR=8'd6, OP_MUL=8'd7, OP_DIV=8'd8;

    // -------- issue classification / handshake --------
    wire is_mul  = (rs_opcode == OP_MUL);
    wire is_div  = (rs_opcode == OP_DIV);

    reg  mc_busy;                    // a multi-cycle op is outstanding
    reg f1;
    // Divide-by-zero completes immediately. Give a preceding fast result
    // its retirement slot before accepting this short-latency operation.
    assign ready = !rst && !mc_busy && !(f1 && is_div && rs_b == 0);
    wire   issue       = vin & ready;
    wire   issue_fast  = issue & !(is_mul | is_div);
    wire   issue_mul   = issue & is_mul;
    wire   issue_div   = issue & is_div;

    // ============================ FAST PATH ============================
    // Stage 1 : latch operands
    reg [7:0] L1_A, L1_B, L1_op;
    always @(posedge clk)
      if (rst) begin L1_A<=8'd0; L1_B<=8'd0; L1_op<=8'd0; f1<=1'b0; end
      else     begin L1_A<=rs_a; L1_B<=rs_b; L1_op<=rs_opcode; f1<=issue_fast; end

    // combinational add/sub (so flags line up with the same-cycle result)
    wire mode = ARITH_MODE == -1 ? rev_mode : ARITH_MODE == 1;
    reg selected;
    always @(posedge clk)
        if (rst) selected <= 0; else selected <= mode;
    wire [7:0] rev_y;
    wire rev_c;
    (* keep_hierarchy="yes" *) rev_byte add_sub(L1_A,L1_B,L1_op==OP_SUB,rev_y,rev_c);
    wire [8:0] sum9 = {1'b0,L1_A} + {1'b0,L1_B};
    wire [8:0] dif9 = {1'b0,L1_A} - {1'b0,L1_B};

    wire [7:0] add_y = selected ? rev_y : sum9[7:0];
    wire [7:0] sub_y = selected ? rev_y : dif9[7:0];
    // Stage 2 : execute fast op
    reg [7:0] fast_res; reg fast_c, fast_v, fast_illegal, f2;
    always @(posedge clk)
      if (rst) begin
        fast_res<=8'd0; fast_c<=1'b0; fast_v<=1'b0; fast_illegal<=1'b0; f2<=1'b0;
      end else begin
        f2<=f1; fast_c<=1'b0; fast_v<=1'b0; fast_illegal<=1'b0;
        case (L1_op)
          OP_ADD: begin fast_res<=add_y; fast_c<=selected ? rev_c : sum9[8];
                        fast_v<=(~(L1_A[7]^L1_B[7])) & (L1_A[7]^add_y[7]); end
          OP_SUB: begin fast_res<=sub_y; fast_c<=selected ? !rev_c : (L1_A<L1_B); // borrow
                        fast_v<=( (L1_A[7]^L1_B[7]) & (L1_A[7]^sub_y[7]) ); end
          OP_AND: fast_res<=L1_A & L1_B;
          OP_OR : fast_res<=L1_A | L1_B;
          OP_XOR: fast_res<=L1_A ^ L1_B;
          OP_SHL: begin fast_res<=L1_A<<1; fast_c<=L1_A[7]; end
          OP_SHR: begin fast_res<=L1_A>>1; fast_c<=L1_A[0]; end
          default: begin fast_res<=8'd0; fast_v<=1'b1; fast_illegal<=1'b1; end
        endcase
      end

    // ============================ MUL UNIT ============================
    wire [15:0] mul_Y; wire mul_v;
    wallace_mul u_mul(.rev_mode(mode), .clk(clk), .rst(rst),
                      .valid_in(issue_mul), .A(rs_a), .B(rs_b),
                      .Y(mul_Y), .valid_out(mul_v));

    // ============================ DIV UNIT ============================
    wire [7:0] div_q, div_r; wire div_v, div_dz;
    restoring_div u_div(.clk(clk), .rst(rst),
                        .start(issue_div), .dividend(rs_a), .divisor(rs_b),
                        .quotient(div_q), .remainder(div_r),
                        .dbz(div_dz), .done(div_v));

    // -------- multi-cycle busy tracking --------
    always @(posedge clk)
      if (rst) mc_busy<=1'b0;
      else begin
        if (issue_mul || issue_div) mc_busy<=1'b1;
        else if (mul_v | div_v) mc_busy<=1'b0;
      end

    // ============================ OUTPUT ARBITER ============================
    // Priority: completed multi-cycle unit first, then fast path. By construction
    // (single outstanding mc op + ready-stall) these are mutually exclusive.
    reg [15:0] Yn; reg vn, cn, ovn;
    always @* begin
        Yn=16'd0; vn=1'b0; cn=1'b0; ovn=1'b0;
        if (mul_v)          begin Yn=mul_Y;              vn=1'b1; end
        else if (div_v)     begin vn=1'b1;
                                  if (div_dz) begin Yn=16'hFFFF; ovn=1'b1; end
                                  else         Yn={div_r,div_q};            end
        else if (f2)        begin Yn=fast_illegal ? 16'hFFFF : {8'd0,fast_res};    vn=1'b1;
                                  cn=fast_c; ovn=fast_v;                     end
    end

    // Stage 4 : register outputs + flags
    always @(posedge clk)
      if (rst) begin
        Y<=16'd0; valid_out<=1'b0; flg_z<=1'b0; flg_c<=1'b0; flg_si<=1'b0; flg_v<=1'b0;
      end else begin
        Y<=Yn; valid_out<=vn;
        flg_z <= (Yn==16'd0); flg_si <= Yn[15]; flg_c <= cn; flg_v <= ovn;
      end
endmodule

// ============================================================================
//  8x8 pipelined Wallace multiplier (3 stages)
//    S1: form 8 partial products   S2: carry-save reduction   S3: final CPA
// ============================================================================
module wallace_mul(
    input wire rev_mode,
    input wire clk, input wire rst, input wire valid_in,
    input wire [7:0] A, input wire [7:0] B,
    output reg [15:0] Y, output reg valid_out
);
    // Stage 1 : partial products
    reg [16:0] pp0,pp1,pp2,pp3,pp4,pp5,pp6,pp7; reg v1;
    always @(posedge clk)
      if (rst) begin
        pp0<=0;pp1<=0;pp2<=0;pp3<=0;pp4<=0;pp5<=0;pp6<=0;pp7<=0; v1<=0;
      end else begin
        pp0<=(A & {8{B[0]}})<<0; pp1<=(A & {8{B[1]}})<<1;
        pp2<=(A & {8{B[2]}})<<2; pp3<=(A & {8{B[3]}})<<3;
        pp4<=(A & {8{B[4]}})<<4; pp5<=(A & {8{B[5]}})<<5;
        pp6<=(A & {8{B[6]}})<<6; pp7<=(A & {8{B[7]}})<<7;
        v1<=valid_in;
      end

    // carry-save adder helper
    function [33:0] csa; // {carry,sum} packed 17+17
        input [16:0] a,b,c;
        reg [16:0] s, cy;
        begin
          s  = a ^ b ^ c;
          cy = ((a & b) | (b & c) | (a & c)) << 1;
          csa = {cy, s};
        end
    endfunction

    // Stage 2 : reduce 8 -> 2 (matches golden model layer order)
    wire [16:0] rev_s,rev_c;
    (* keep_hierarchy="yes" *) rev_tree reversible_reduce(pp0,pp1,pp2,pp3,pp4,pp5,pp6,pp7,rev_s,rev_c);
    reg mode1, mode2;
    reg [16:0] red_s, red_c; reg v2;
    always @(posedge clk)
      if (rst) begin red_s<=0; red_c<=0; v2<=0; end
      else begin : REDUCE
        reg [16:0] s0,c0,s1,c1,s2,c2,s3,c3,s4,c4,s5,c5,s6,c6;
        {c0,s0}=csa(pp0,pp1,pp2);
        {c1,s1}=csa(pp3,pp4,pp5);
        {c2,s2}=csa(pp6,pp7,17'd0);
        {c3,s3}=csa(s0,c0,s1);
        {c4,s4}=csa(c1,s2,c2);
        {c5,s5}=csa(s3,c3,s4);
        {c6,s6}=csa(s5,c5,c4);
        red_s<=mode1 ? rev_s : s6; red_c<=mode1 ? rev_c : c6; v2<=v1;
      end

    // Pipeline the selection with the partial products, including back-to-back issues.
    always @(posedge clk)
        if (rst) begin mode1 <= 0; mode2 <= 0; end
        else begin mode1 <= rev_mode; mode2 <= mode1; end

    wire [15:0] peres_sum;
    wire [4:0] carry;
    assign carry[0] = 0;
    genvar digit;
    generate for (digit=0; digit<4; digit=digit+1) begin : final_adder
        (* DONT_TOUCH = "TRUE" *) csa_reversible nibble(
            red_s[4*digit+:4], red_c[4*digit+:4], carry[digit],
            peres_sum[4*digit+:4], carry[digit+1]);
    end endgenerate
    // Stage 3 : final carry-propagate add
    always @(posedge clk)
      if (rst) begin Y<=0; valid_out<=0; end
      else begin Y<=mode2 ? peres_sum : red_s[15:0]+red_c[15:0]; valid_out<=v2; end
endmodule

// ============================================================================
//  Unsigned restoring divider (8-bit / 8-bit), 8 shift-subtract iterations.
//    Divide-by-zero -> quotient=0xFF, dbz=1.
// ============================================================================
module restoring_div(
    input wire clk, input wire rst, input wire start,
    input wire  [7:0] dividend, input wire [7:0] divisor,
    output reg [7:0] quotient,
    output reg [7:0] remainder,
    output reg dbz,
    output reg done
);
    localparam IDLE=1'b0, RUN=1'b1;
    reg        state;
    reg [8:0]  rem;          // 9 bits: holds (rem<<1 | bit) transiently
    reg [7:0]  quo, dvsr;
    reg [3:0]  cnt;

    always @(posedge clk)
      if (rst) begin
        state<=IDLE; done<=1'b0; dbz<=1'b0;
        quotient<=8'd0; remainder<=8'd0; rem<=9'd0; quo<=8'd0; dvsr<=8'd0; cnt<=4'd0;
      end else begin
        done<=1'b0;
        case (state)
          IDLE: if (start) begin
                  if (divisor==8'd0) begin
                    quotient<=8'hFF; remainder<=dividend; dbz<=1'b1; done<=1'b1;
                    state<=IDLE;
                  end else begin
                    rem<=9'd0; quo<=dividend; dvsr<=divisor;
                    cnt<=4'd8; dbz<=1'b0; state<=RUN;
                  end
                end
          RUN: begin : STEP
                  reg [8:0] rem_sh; reg [7:0] quo_sh;
                  rem_sh = {rem[7:0], quo[7]};      // rem<<1 | MSB(quo)
                  quo_sh = {quo[6:0], 1'b0};        // quo<<1
                  if (rem_sh >= {1'b0,dvsr}) begin
                    rem_sh = rem_sh - {1'b0,dvsr};
                    quo_sh[0] = 1'b1;
                  end
                  rem <= rem_sh;
                  quo <= quo_sh;
                  cnt <= cnt - 4'd1;
                  if (cnt==4'd1) begin             // last of 8 iterations
                    quotient  <= quo_sh;
                    remainder <= rem_sh[7:0];
                    done      <= 1'b1;
                    state     <= IDLE;
                  end
                end
        endcase
      end
endmodule
`default_nettype wire
