`default_nettype none
`timescale 1ns/1ps
module mac (
    input  wire        clk,
    input  wire        rst,
    input  wire        cycle_enable,
    input  wire [7:0]  A,
    input  wire [7:0]  B,
    output wire [31:0] mac_out,
    output wire        vout,
    output wire        ready
);

    mac_shared engine(clk,rst,cycle_enable,A,B,1'b1,1'b0,mac_out,,vout,ready);
endmodule

module mac_shared (
    input  wire        clk,
    input  wire        rst,
    input  wire        cycle_enable,
    input  wire [7:0]  A,
    input  wire [7:0]  B,
    input wire accumulate, clear,
    output wire [31:0] mac_out,
    output wire [15:0] product,
    output wire        vout,
    output wire        ready
);

wire booth_done;
wire booth_busy;
assign ready = !rst && !booth_busy;

// ---------- Booth wires ----------
wire [15:0] booth_product;


// ---------- Booth instance ----------
booth booth_u (
    .CLK(clk),
    .rst(rst),
    .ENABLE(cycle_enable && ready),
    .Qin(B),
    .M(A),
    .PRODUCT(booth_product),
    .DONE(booth_done),
    .BUSY(booth_busy)
);


// ---------- Stage 3 : Accumulate ----------
// Addition wraps modulo 2^32.
reg signed [31:0] ACC;
reg do_accumulate;
always @(posedge clk)
    if (rst) do_accumulate <= 0;
    else if (cycle_enable && ready) do_accumulate <= accumulate;
assign product = booth_product;

always @(posedge clk) begin
    if (rst)
        ACC <= 0;
    else if (clear) ACC <= 0;
    else if (booth_done && do_accumulate)
        ACC <= ACC + {{16{booth_product[15]}}, booth_product};
end


reg vout_r;
always @(posedge clk) begin
    if (rst) vout_r <= 0;
    else     vout_r <= booth_done;
end
assign mac_out = ACC;
assign vout = vout_r;

endmodule



module booth (
    input  wire        CLK,
    input  wire        rst,
    input  wire        ENABLE,
    input  wire [7:0]  Qin,
    input  wire [7:0]  M,
    output reg  [15:0] PRODUCT,
    output reg         DONE,
    output wire        BUSY
);

reg signed [8:0] A;
reg signed [8:0] multiplicand;
reg signed [7:0] Q;
reg signed [8:0] A_next;
reg              Q1;
reg [3:0]        count;

assign BUSY = (count != 0);

// Booth recoding and the following arithmetic shift use a guard bit.
always @* begin
    A_next = A;
    case ({Q[0], Q1})
        2'b01: A_next = A + multiplicand;
        2'b10: A_next = A - multiplicand;
        default: A_next = A;
    endcase
end

always @(posedge CLK) begin
    if (rst) begin
        A <= 0;
        multiplicand <= 0;
        Q <= 0;
        Q1 <= 0;
        count <= 0;
        PRODUCT <= 0;
        DONE <= 0;
    end

    // LOAD
    else if (ENABLE && count == 0) begin
        A <= 0;
        Q <= Qin;
        multiplicand <= {M[7], M};
        Q1 <= 0;
        count <= 8;
        DONE <= 0;
    end

    // RUN
    else if (count > 0) begin

        // shift
        Q1 <= Q[0];
        Q  <= {A_next[0], Q[7:1]};
        A  <= A_next >>> 1;

        count <= count - 1;

        if (count == 1) begin
            PRODUCT <= {A_next[8:0], Q[7:1]};
            DONE <= 1;
        end
        else begin
            DONE <= 0;
        end
    end

    else begin
        DONE <= 0;
    end
end

endmodule
`default_nettype wire
